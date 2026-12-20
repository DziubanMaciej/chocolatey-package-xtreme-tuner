$ErrorActionPreference = 'Stop'

$toolsDir = $(Split-Path -parent $MyInvocation.MyCommand.Definition)
. (Join-Path $toolsDir "helpers.ps1")
if ((Get-ProcessorBits 64)) {
    $uninstallerPath = "HKLM:\SOFTWARE\Wow6432Node\Microsoft\Windows\CurrentVersion\Uninstall\XtremeTuner"
} else {
    $uninstallerPath = "HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\XtremeTuner"
}
$uninstallerPath = (Get-ItemProperty $uninstallerPath).UninstallString.split(' ')[0]
$uninstallerPath = (Get-Item $uninstallerPath).FullName
Write-Host "XtremeTuner uninstaller is $uninstallerPath"

$temporaryFolder = "$Env:Temp\$(Get-Random)"
mkdir $temporaryFolder -Force
Copy-Item (Join-Path $toolsDir "*.ahk") $temporaryFolder\

try {
    Invoke-AhkDrivenProcess -FilePath $uninstallerPath -AhkScript "$temporaryFolder\uninstall.ahk"
} finally {
    Write-Host "Removing temporary folder $temporaryFolder"
    Remove-Item $temporaryFolder -Force -Recurse -ErrorAction SilentlyContinue
}
