#requires -Version 5.1
$ErrorActionPreference = 'Continue'
Unregister-ScheduledTask -TaskName 'nCore aktivitás-ellenőrző' -Confirm:$false -ErrorAction SilentlyContinue
$desktop = [Environment]::GetFolderPath('Desktop')
foreach ($name in @('nCore belépés visszaigazolása.lnk','nCore jelszó frissítése.lnk','nCore csomag eltávolítása.lnk')) {
    Remove-Item -LiteralPath (Join-Path $desktop $name) -Force -ErrorAction SilentlyContinue
}
Write-Host 'Az ütemezett feladat és parancsikonok törölve. A helyi napló és titkosított adat megőrzéséhez töröld kézzel ezt a mappát:'
Write-Host (Join-Path $env:LOCALAPPDATA 'nCoreActivityCheck')
