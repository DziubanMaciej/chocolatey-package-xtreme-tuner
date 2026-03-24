$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

# Constants to update for new versions:
$fileId = "1jOAxrr4qZcG9GzY0q8Iinhy6TFxjkgS-"
$compressedInstallerName = "XtremeTuner_en_v1.1.0.5.rar"
$installerName = "XtremeTuner_en_v1.1.0.5.EXE"

# Parse package params
$packageParams = Get-PackageParameters
$noAutohotkey = $packageParams.noAutohotkey
$installDir = $packageParams.installDir
if ($installDir -and $noAutohotkey) {
    throw "Cannot specify /installDir with /noAutohotkey"
}
$toolsDir = "$(Split-Path -parent $MyInvocation.MyCommand.Definition)"

# Download the installer from Google Drive. Yes, that's how they distribute it.
# To get the file id, right click on the file on Google Drive, select Share->Copy link. Extract the ID from the link.
# Example link: https://drive.google.com/file/d/1jOAxrr4qZcG9GzY0q8Iinhy6TFxjkgS-/view?usp=drive_link
$session = New-Object Microsoft.PowerShell.Commands.WebRequestSession
Invoke-WebRequest -Uri "https://drive.google.com/uc?export=download&confirm=t&id=$fileId" -WebSession $session -OutFile $toolsDir\$compressedInstallerName

# Unpack the package
Get-ChocolateyUnzip -FileFullPath $toolsDir\$compressedInstallerName -Destination $toolsDir

# Install the package either with Autohotkey or by showing the Gui
$installArgs = @{
    PackageName    = $packageName
    FileType       = "exe"
    SilentArgs     = "/S"
    File           = "$toolsDir\$installerName"
    ValidExitCodes = @(0)
}
if (-not $noAutohotkey) {
    if ($installDir) {
        Write-Host "Overriding installation path to $installDir"
    }
    $installArgs.SilentArgs = ""
    $ahkFile = Join-Path $toolsDir "install.ahk"
    Write-Host "Running $ahkFile"
    $ahkProc = Start-Process -FilePath 'AutoHotKey' `
                             -ArgumentList "`"$ahkFile`" `"$installDir`"" `
                             -PassThru
}
Install-ChocolateyInstallPackage @installArgs
