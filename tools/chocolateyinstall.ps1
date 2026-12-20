$ErrorActionPreference = 'Stop'
$ProgressPreference = 'SilentlyContinue'

# Constants to update for new versions:
$fileId = "1pv-2CEsi8uSSu4h8Bm5eyyziol-QpbqS"
$checksum = "B2C818809012D0685A121D1BF9E13C0C648082E414634ABBBAE3B855A7FC0AD0"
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
. (Join-Path $toolsDir "helpers.ps1")

# Download the installer from Google Drive. Yes, that's how they distribute it.
# The folder is linked from https://kfa2.com/en/software/xtreme-tuner-app/ ("DOWNLOAD (Gaming Gear Support & GPU only)").
# To get the file id, right click on the file on Google Drive, select Share->Copy link. Extract the ID from the link.
# Example link: https://drive.google.com/file/d/1pv-2CEsi8uSSu4h8Bm5eyyziol-QpbqS/view?usp=drive_link
# Galax replaces files there without changing the version, so the checksum makes sure we install what was tested.
$session = New-Object Microsoft.PowerShell.Commands.WebRequestSession
Invoke-WebRequest -Uri "https://drive.google.com/uc?export=download&confirm=t&id=$fileId" -WebSession $session -OutFile $toolsDir\$compressedInstallerName
Get-ChecksumValid -File $toolsDir\$compressedInstallerName -Checksum $checksum -ChecksumType sha256

# Unpack the package
Get-ChocolateyUnzip -FileFullPath $toolsDir\$compressedInstallerName -Destination $toolsDir

# Install the package either with Autohotkey or silently
if ($noAutohotkey) {
    $installArgs = @{
        PackageName    = $packageName
        FileType       = "exe"
        SilentArgs     = "/S"
        File           = "$toolsDir\$installerName"
        ValidExitCodes = @(0)
    }
    Install-ChocolateyInstallPackage @installArgs
} else {
    if ($installDir) {
        Write-Host "Overriding installation path to $installDir"
    }
    # Install-ChocolateyInstallPackage does this as well, otherwise Chocolatey adds the installer to PATH
    New-Item "$toolsDir\$installerName.ignore" -ItemType File -Force | Out-Null
    Invoke-AhkDrivenProcess -FilePath "$toolsDir\$installerName" `
                            -AhkScript (Join-Path $toolsDir "install.ahk") `
                            -AhkArgs @($installDir)
}
