# Runs an (un)installer together with an AutoHotkey script driving its GUI. The script's log is forwarded to the
# output while it runs, so if anything hangs, the last line shows at which step. Fails when the script fails, or
# after $TimeoutSeconds, which is below Chocolatey's default timeout, so the log is printed in any case.
function Invoke-AhkDrivenProcess {
    param(
        [Parameter(Mandatory = $true)] [string] $FilePath,
        [Parameter(Mandatory = $true)] [string] $AhkScript,
        [string[]] $AhkArgs = @(),
        [int[]] $ValidExitCodes = @(0),
        [int] $TimeoutSeconds = 1800
    )

    $logFile = [IO.Path]::ChangeExtension($AhkScript, "log")
    $stdoutFile = [IO.Path]::ChangeExtension($AhkScript, "stdout.log")
    Remove-Item $logFile, $stdoutFile -Force -ErrorAction SilentlyContinue

    # Run AutoHotkey directly instead of through the shim, so that killing it actually stops the script.
    # Trailing backslashes are doubled, so they don't escape the closing quote.
    $ahkExe = Join-Path $env:ChocolateyInstall "lib\autohotkey.portable\tools\AutoHotkey.exe"
    $ahkArgList = @("/ErrorStdOut") + (@($AhkScript, $logFile, (Split-Path -Leaf $FilePath)) + $AhkArgs | ForEach-Object {
        "`"$($_ -replace '(\\+)$', '$1$1')`""
    })
    Write-Host "Running $AhkScript"
    $ahk = Start-Process -FilePath $ahkExe -ArgumentList $ahkArgList -RedirectStandardOutput $stdoutFile -PassThru
    $null = $ahk.Handle  # Keeps the process handle, without it ExitCode is unavailable after the process exits

    Write-Host "Running $FilePath"
    $process = Start-Process -FilePath $FilePath -PassThru
    $null = $process.Handle

    $printedLines = 0
    $deadline = (Get-Date).AddSeconds($TimeoutSeconds)
    try {
        while (-not $process.HasExited) {
            $printedLines = Write-AhkLog $logFile $printedLines
            if ($ahk.HasExited -and $ahk.ExitCode -ne 0) {
                throw "AutoHotkey script $AhkScript failed with exit code $($ahk.ExitCode)"
            }
            if ((Get-Date) -gt $deadline) {
                throw "Timed out after $TimeoutSeconds s waiting for $FilePath"
            }
            Start-Sleep -Milliseconds 500
        }

        # The script exits right after its last click, so it should be done by now
        if (-not $ahk.WaitForExit(30000)) {
            throw "AutoHotkey script $AhkScript did not finish after $FilePath exited"
        }
        if ($ahk.ExitCode -ne 0) {
            throw "AutoHotkey script $AhkScript failed with exit code $($ahk.ExitCode)"
        }
        if ($ValidExitCodes -notcontains $process.ExitCode) {
            throw "$FilePath exited with code $($process.ExitCode)"
        }
        $printedLines = Write-AhkLog $logFile $printedLines
        Write-Host "$FilePath finished with exit code $($process.ExitCode)"
    } finally {
        foreach ($p in @($process, $ahk)) {
            if (-not $p.HasExited) {
                Write-Warning "Terminating $($p.ProcessName) (pid $($p.Id))"
                $p.Kill()
                $p.WaitForExit(10000) | Out-Null
            }
        }
        $printedLines = Write-AhkLog $logFile $printedLines

        # AutoHotkey reports script errors and warnings to stdout
        if (Test-Path $stdoutFile) {
            Get-Content $stdoutFile | Where-Object { $_ } | ForEach-Object { Write-Warning "AutoHotkey: $_" }
        }
    }
}

# Print lines appended to the AutoHotkey log since the last call. Returns the new number of printed lines.
function Write-AhkLog([string] $LogFile, [int] $PrintedLines) {
    if (-not (Test-Path $LogFile)) {
        return $PrintedLines
    }
    try {
        # Allow AutoHotkey to keep appending meanwhile
        $stream = [IO.File]::Open($LogFile, 'Open', 'Read', 'ReadWrite, Delete')
        try {
            $content = (New-Object IO.StreamReader($stream)).ReadToEnd()
        } finally {
            $stream.Dispose()
        }
    } catch [IO.IOException] {
        return $PrintedLines  # Locked by a write in progress, the next call will catch up
    }

    # The last element is empty, or an incomplete line if a write is in progress
    $lines = $content -split "`r?`n"
    for ($i = $PrintedLines; $i -lt $lines.Count - 1; $i++) {
        Write-Host "[AHK] $($lines[$i])"
    }
    return [Math]::Max($PrintedLines, $lines.Count - 1)
}
