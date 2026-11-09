#NoEnv  ; Recommended for performance and compatibility with future AutoHotkey releases.
#NoTrayIcon
#Warn  ; Enable warnings to assist with detecting common errors.
SetWorkingDir %A_ScriptDir%  ; Ensures a consistent starting directory.
SetTitleMatchMode, 3

global WaitTimeoutMs := 600000  ; Give up on any single step after 10 minutes
global ClickRetryMs := 5000     ; Click again if nothing happened after this time
global TargetPid := 0           ; Process of the installer/uninstaller, set by the main script

; Kill the (un)installer, so Chocolatey fails immediately instead of waiting for its own timeout.
Fail(message) {
    FileAppend, % "AHK failure: " message "`n", *
    if TargetPid {
        Process, Close, %TargetPid%
    }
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

; Wait until a page identified by text of a static control is displayed. Returns the full text.
WaitForPage(pageControl, pagePrefix, windowName) {
    start := A_TickCount
    while !IsPageShown(pageControl, pagePrefix, windowName) {
        if (A_TickCount - start > WaitTimeoutMs) {
            Fail("timed out waiting for page '" pagePrefix "' in '" windowName "'")
        }
        Sleep, 100
    }
    return GetControlText(pageControl, windowName)
}

WaitForButton(controlName, controlText, windowName) {
    start := A_TickCount
    while !IsButtonReady(controlName, controlText, windowName) {
        if (A_TickCount - start > WaitTimeoutMs) {
            Fail("timed out waiting for button '" controlText "' in '" windowName "'")
        }
        Sleep, 100
    }
}

; BM_CLICK is handled by the button itself, so unlike synthesized mouse clicks it does not depend on window
; focus or cursor position. It's posted, because buttons opening modal dialogs would block SendMessage.
PostClick(controlName, windowName) {
    PostMessage, 0x00F5, 0, 0, %controlName%, %windowName%  ; BM_CLICK
}

; Click a button and keep clicking until isDone() reports the click took effect.
ClickUntil(controlName, controlText, windowName, isDone) {
    start := A_TickCount
    Loop {
        WaitForButton(controlName, controlText, windowName)
        PostClick(controlName, windowName)
        clickTime := A_TickCount
        while (A_TickCount - clickTime < ClickRetryMs) {
            Sleep, 100
            if isDone.Call() {
                return
            }
        }
        if (A_TickCount - start > WaitTimeoutMs) {
            Fail("clicking '" controlText "' in '" windowName "' had no effect")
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
