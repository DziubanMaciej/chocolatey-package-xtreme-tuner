#NoEnv  ; Recommended for performance and compatibility with future AutoHotkey releases.
#NoTrayIcon
#Warn All, StdOut  ; Enable warnings, but don't show them as a MsgBox, which would hang an unattended run.
SetWorkingDir %A_ScriptDir%  ; Ensures a consistent starting directory.
SetTitleMatchMode, 3

global WaitTimeoutMs := 600000  ; Give up on any single step after 10 minutes
global ClickRetryMs := 5000     ; Click again if nothing happened after this time
global HeartbeatMs := 30000     ; Report long waits this often, so a hang is distinguishable from a slow step
global LogFile := "*"           ; Log destination, set by the main script. Stdout by default.
global TargetPid := 0           ; Process of the installer/uninstaller, set by the main script
global TargetProcessName := ""  ; Executable name of the installer/uninstaller, for diagnostics

LogInfo(message) {
    WriteLog("INFO ", message)
}
LogWarn(message) {
    WriteLog("WARN ", message)
}
LogError(message) {
    WriteLog("ERROR", message)
}

; Each line is appended with a single write, so a reader polling the file never sees half of it.
WriteLog(level, message) {
    FormatTime, timestamp,, yyyy-MM-dd HH:mm:ss
    line := timestamp "." A_MSec " " level " " message "`n"
    ; The reader may briefly hold the file open, so retry
    Loop, 10 {
        FileAppend, % line, % LogFile, UTF-8
        if !ErrorLevel {
            return
        }
        Sleep, 50
    }
}

; Button labels contain accelerator markers, e.g. "&Next >"
Label(controlText) {
    return StrReplace(controlText, "&")
}

; Log the visible windows and, for the (un)installer's windows, their titles and controls, so a failure shows
; what was actually on the screen instead of the expected page. Titles of other windows are not logged, as they
; may contain user's data.
LogWindows() {
    LogInfo("Visible windows:")
    WinGet, ids, List
    Loop, %ids% {
        id := ids%A_Index%
        WinGetTitle, title, ahk_id %id%
        WinGetClass, class, ahk_id %id%
        WinGet, pid, PID, ahk_id %id%
        WinGet, exe, ProcessName, ahk_id %id%
        isTarget := (pid == TargetPid) or (TargetProcessName != "" and exe = TargetProcessName)
        if !isTarget {
            if (title != "") {
                LogInfo("  class=" class " exe=" exe " pid=" pid)
            }
            continue
        }
        LogInfo("  '" title "' class=" class " exe=" exe " pid=" pid)
        WinGet, controls, ControlList, ahk_id %id%
        Loop, Parse, controls, `n
        {
            ControlGet, isVisible, Visible,, %A_LoopField%, ahk_id %id%
            ControlGet, isEnabled, Enabled,, %A_LoopField%, ahk_id %id%
            text := StrReplace(GetControlText(A_LoopField, "ahk_id " id), "`r`n", " ")
            LogInfo("    " A_LoopField " visible=" isVisible " enabled=" isEnabled " text='" text "'")
        }
    }
}

; Kill the (un)installer, so Chocolatey fails immediately instead of waiting for its own timeout.
Fail(message) {
    LogError(message)
    LogWindows()
    ; Before the window is found, the PowerShell side terminates the process it started
    if TargetPid {
        LogInfo("Terminating process " TargetPid)
        Process, Close, %TargetPid%
    }
    LogError("Automation aborted")
    ExitApp, 1
}

GetControlText(controlName, windowName) {
    ControlGetText, text, %controlName%, %windowName%
    return ErrorLevel ? "" : text
}

IsPageShown(pageControl, pagePrefix, windowName) {
    if !WinExist(windowName) {
        return false
    }
    ControlGet, isVisible, Visible,, %pageControl%, %windowName%
    return !ErrorLevel and isVisible and InStr(GetControlText(pageControl, windowName), pagePrefix) == 1
}

IsButtonReady(controlName, controlText, windowName) {
    ControlGet, isVisible, Visible,, %controlName%, %windowName%
    if ErrorLevel or !isVisible {
        return false
    }
    ControlGet, isEnabled, Enabled,, %controlName%, %windowName%
    return isEnabled and GetControlText(controlName, windowName) == controlText
}

; Wait until condition() returns true. Long waits are reported periodically and fail after WaitTimeoutMs.
WaitUntil(description, condition) {
    start := A_TickCount
    nextReport := start + HeartbeatMs
    while !condition.Call() {
        if (A_TickCount - start > WaitTimeoutMs) {
            Fail("Timed out after " WaitTimeoutMs // 1000 " s waiting for " description)
        }
        if (A_TickCount >= nextReport) {
            LogInfo("Still waiting for " description " (" (A_TickCount - start) // 1000 " s)")
            nextReport += HeartbeatMs
        }
        Sleep, 100
    }
}

; Wait until a page identified by text of a static control is displayed. Returns the full text.
WaitForPage(pageControl, pagePrefix, windowName) {
    WaitUntil("page '" pagePrefix "'", Func("IsPageShown").Bind(pageControl, pagePrefix, windowName))
    return GetControlText(pageControl, windowName)
}

WaitForButton(controlName, controlText, windowName) {
    WaitUntil("button '" Label(controlText) "'", Func("IsButtonReady").Bind(controlName, controlText, windowName))
}

; BM_CLICK is handled by the button itself, so unlike synthesized mouse clicks it does not depend on window
; focus or cursor position. It's posted, because buttons opening modal dialogs would block SendMessage.
PostClick(controlName, windowName) {
    PostMessage, 0x00F5, 0, 0, %controlName%, %windowName%  ; BM_CLICK
}

; Click a button and keep clicking until isDone() reports the click took effect.
ClickUntil(controlName, controlText, windowName, isDone) {
    start := A_TickCount
    attempt := 0
    Loop {
        WaitForButton(controlName, controlText, windowName)
        attempt++
        if (attempt == 1) {
            LogInfo("Clicking '" Label(controlText) "'")
        } else {
            LogWarn("Click on '" Label(controlText) "' had no effect after " ClickRetryMs // 1000 " s, clicking again (attempt " attempt ")")
        }
        PostClick(controlName, windowName)
        clickTime := A_TickCount
        while (A_TickCount - clickTime < ClickRetryMs) {
            Sleep, 100
            if isDone.Call() {
                return
            }
        }
        if (A_TickCount - start > WaitTimeoutMs) {
            Fail("Clicking '" Label(controlText) "' in '" windowName "' had no effect after " attempt " attempts")
        }
    }
}

; Click a button which moves the wizard away from the current page.
ClickToLeavePage(controlName, controlText, pageControl, pagePrefix, windowName) {
    WaitForPage(pageControl, pagePrefix, windowName)
    ClickUntil(controlName, controlText, windowName, Func("IsPageLeft").Bind(pageControl, pagePrefix, windowName))
}
IsPageLeft(pageControl, pagePrefix, windowName) {
    return !IsPageShown(pageControl, pagePrefix, windowName)
}
