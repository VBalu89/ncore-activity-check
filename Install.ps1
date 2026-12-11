#requires -Version 5.1
$ErrorActionPreference = 'Stop'
$appDir = Join-Path $env:LOCALAPPDATA 'nCoreActivityCheck'
New-Item -ItemType Directory -Force -Path $appDir | Out-Null
$dataDir = Join-Path $appDir 'Data'
New-Item -ItemType Directory -Force -Path $dataDir | Out-Null

$user = Read-Host 'nCore felhasználónév (opcionális; csak DPAPI-val védett helyi adatként tároljuk)'
$password = Read-Host 'nCore jelszó (opcionális; Enterrel kihagyható)' -AsSecureString
if ($password.Length -gt 0) {
    $encrypted = ConvertFrom-SecureString -SecureString $password
    [ordered]@{ Username = $user; PasswordDpapi = $encrypted; UpdatedUtc = [DateTime]::UtcNow.ToString('o') } |
        ConvertTo-Json | Set-Content -LiteralPath (Join-Path $dataDir 'credential.json') -Encoding UTF8
}

$source = Join-Path $PSScriptRoot 'Run-Check.ps1'
$hiddenRunner = Join-Path $PSScriptRoot 'Run-Check-Hidden.vbs'
$confirm = Join-Path $PSScriptRoot 'Confirm-Success.ps1'
$update = Join-Path $PSScriptRoot 'Update-Password.ps1'
$uninstall = Join-Path $PSScriptRoot 'Uninstall.ps1'
foreach ($file in @($source,$hiddenRunner,$confirm,$update,$uninstall)) { if (-not (Test-Path -LiteralPath $file)) { throw "Hiányzó csomagfájl: $file" } }

# Tasks use the current user's interactive session so notifications and the browser are visible.
$taskName = 'nCore aktivitás-ellenőrző'
$ps = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
$wscript = Join-Path $env:SystemRoot 'System32\wscript.exe'
$arg = '//B //NoLogo "{0}"' -f $hiddenRunner
$escapedPs = [Security.SecurityElement]::Escape($wscript)
$escapedArg = [Security.SecurityElement]::Escape($arg)
$sid = [Security.Principal.WindowsIdentity]::GetCurrent().User.Value
$startBoundary = [DateTime]::Now.AddMinutes(1).ToString('s')
$xml = @"
<?xml version="1.0" encoding="UTF-16"?>
<Task version="1.4" xmlns="http://schemas.microsoft.com/windows/2004/02/mit/task">
 <Triggers>
  <LogonTrigger><Enabled>true</Enabled><UserId>$sid</UserId></LogonTrigger>
  <EventTrigger><Enabled>true</Enabled><Subscription><![CDATA[<QueryList><Query Id="0" Path="System"><Select Path="System">*[System[Provider[@Name='Microsoft-Windows-Power-Troubleshooter'] and EventID=1]]</Select></Query></QueryList>]]></Subscription></EventTrigger>
  <TimeTrigger><Repetition><Interval>PT24H</Interval><Duration>P3650D</Duration><StopAtDurationEnd>false</StopAtDurationEnd></Repetition><StartBoundary>$startBoundary</StartBoundary><Enabled>true</Enabled></TimeTrigger>
 </Triggers>
 <Principals><Principal id="Author"><UserId>$sid</UserId><LogonType>InteractiveToken</LogonType><RunLevel>LeastPrivilege</RunLevel></Principal></Principals>
 <Settings><MultipleInstancesPolicy>IgnoreNew</MultipleInstancesPolicy><DisallowStartIfOnBatteries>false</DisallowStartIfOnBatteries><StopIfGoingOnBatteries>false</StopIfGoingOnBatteries><AllowHardTerminate>true</AllowHardTerminate><StartWhenAvailable>true</StartWhenAvailable><RunOnlyIfNetworkAvailable>false</RunOnlyIfNetworkAvailable><IdleSettings><StopOnIdleEnd>false</StopOnIdleEnd><RestartOnIdle>false</RestartOnIdle></IdleSettings><AllowStartOnDemand>true</AllowStartOnDemand><Enabled>true</Enabled><Hidden>true</Hidden><ExecutionTimeLimit>PT5M</ExecutionTimeLimit><Priority>7</Priority></Settings>
 <Actions Context="Author"><Exec><Command>$escapedPs</Command><Arguments>$escapedArg</Arguments><WorkingDirectory>$([Security.SecurityElement]::Escape($PSScriptRoot))</WorkingDirectory></Exec></Actions>
</Task>
"@
Register-ScheduledTask -TaskName $taskName -Xml $xml -Force | Out-Null

$desktop = [Environment]::GetFolderPath('Desktop')
$shell = New-Object -ComObject WScript.Shell
foreach ($item in @(@('nCore belépés visszaigazolása',$confirm),@('nCore jelszó frissítése',$update),@('nCore csomag eltávolítása',$uninstall))) {
    $shortcut = $shell.CreateShortcut((Join-Path $desktop ($item[0] + '.lnk')))
    $shortcut.TargetPath = $ps
    $shortcut.Arguments = '-NoProfile -ExecutionPolicy Bypass -File "{0}"' -f $item[1]
    $shortcut.WorkingDirectory = $PSScriptRoot
    $shortcut.Save()
}
Write-Host "Telepítve. Ütemezett feladat: $taskName. Első ellenőrzés indítása..."
& $source -Force