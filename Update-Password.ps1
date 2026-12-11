#requires -Version 5.1
$ErrorActionPreference = 'Stop'
$data = Join-Path $env:LOCALAPPDATA 'nCoreActivityCheck\Data'
New-Item -ItemType Directory -Force -Path $data | Out-Null
$path = Join-Path $data 'credential.json'
$user = ''
if (Test-Path -LiteralPath $path) { try { $user = (Get-Content -LiteralPath $path -Raw | ConvertFrom-Json).Username } catch {} }
if (-not $user) { $user = Read-Host 'nCore felhasználónév (opcionális)' }
$secure = Read-Host 'Új nCore-jelszó (Enterrel kihagyható)' -AsSecureString
if ($secure.Length -eq 0) { Write-Host 'Nem történt módosítás.'; exit 0 }
$encrypted = ConvertFrom-SecureString -SecureString $secure
[ordered]@{ Username = $user; PasswordDpapi = $encrypted; UpdatedUtc = [DateTime]::UtcNow.ToString('o') } |
    ConvertTo-Json | Set-Content -LiteralPath $path -Encoding UTF8
Write-Host 'A jelszó DPAPI CurrentUser védelemmel frissítve; az esedékes automatikus belépési próbálkozás ezt az adatot használja.'
