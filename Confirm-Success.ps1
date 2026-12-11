#requires -Version 5.1
$ErrorActionPreference = 'Stop'
$data = Join-Path $env:LOCALAPPDATA 'nCoreActivityCheck\Data'
New-Item -ItemType Directory -Force -Path $data | Out-Null
$now = [DateTime]::UtcNow
[ordered]@{ LastConfirmedSuccessUtc = $now.ToString('o'); Confirmation = 'User confirmed manually' } |
    ConvertTo-Json | Set-Content -LiteralPath (Join-Path $data 'state.json') -Encoding UTF8
Add-Content -LiteralPath (Join-Path (Split-Path $data -Parent) 'activity.log') -Value ("{0:u} A felhasználó kézzel visszaigazolta a sikeres belépést." -f $now) -Encoding UTF8
Add-Type -AssemblyName System.Windows.Forms
[System.Windows.Forms.MessageBox]::Show('Rögzítve: a következő automatikus ellenőrzés 24 óra múlva esedékes.','nCore aktivitás-ellenőrző') | Out-Null
