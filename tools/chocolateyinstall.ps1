$ErrorActionPreference = 'Stop'

$packageParams = Get-PackageParameters
$noAutohotkey = $packageParams.noAutohotkey
$installDir = $packageParams.installDir
if ($installDir -and $noAutohotkey) {
    throw "Cannot specify /installDir with /noAutohotkey"
}
$toolsDir = "$(Split-Path -parent $MyInvocation.MyCommand.Definition)"

$installArgs = @{
    PackageName    = $packageName
    FileType       = "exe"
    SilentArgs     = "/S"
    File           = "$toolsDir\XtremeTuner_en_v1.1.0.5.EXE"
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
