#Include %A_ScriptDir%
#Include utils.ahk

; Arguments: <log file> <installer executable name> [installation path]
installPath := ""
if A_Args.Length() >= 1 {
    LogFile := A_Args[1]
}
if A_Args.Length() >= 2 {
    TargetProcessName := A_Args[2]
}
if A_Args.Length() >= 3 {
    installPath := A_Args[3]
}
LogInfo("Installation automation started (AutoHotkey " A_AhkVersion ", admin=" A_IsAdmin ", installer=" TargetProcessName ")")
LogInfo("Installation path: " (installPath ? installPath : "installer default"))

; The installer also shows a progress window titled "XtremeTuner", so match on window class
wizard := "XtremeTuner ahk_class GLBSWizard"

; First screen, welcome
LogInfo("[1/4] Waiting for installer window")
WaitForPage("Static2", "Welcome to XtremeTuner Setup", wizard)
WinGet, TargetPid, PID, %wizard%
LogInfo("Installer window found (pid " TargetPid ")")
ClickToLeavePage("Button1", "&Next >", "Static2", "Welcome to XtremeTuner Setup", wizard)

; Second screen, select installation path and click Next
LogInfo("[2/4] Destination folder")
WaitForPage("Static2", "Setup will install XtremeTuner in the following folder", wizard)
if installPath {
    dialog := "Select Destination Directory ahk_class #32770"
    ClickUntil("Button5", "B&rowse...", wizard, Func("WinExist").Bind(dialog))
    WaitForButton("Button1", "OK", dialog)
    LogInfo("Entering installation path")
    ControlSetText, Edit1, %installPath%, %dialog%
    ClickUntil("Button1", "OK", dialog, Func("IsDestinationDialogDone").Bind(dialog))
    if WinExist(dialog) {
        Fail("Installer rejected installation path " installPath)
    }
    if !IsSameFolder(GetControlText("Static3", wizard), installPath) {
        Fail("Installer did not accept installation path " installPath)
    }
}
LogInfo("Destination folder: " GetControlText("Static3", wizard))
ClickToLeavePage("Button1", "&Next >", "Static2", "Setup will install XtremeTuner in the following folder", wizard)

; Third screen, click Next and start installation
LogInfo("[3/4] Ready to install")
ClickToLeavePage("Button1", "&Next >", "Static2", "You are now ready to install XtremeTuner", wizard)

; Wait for installation to end and click Finish
LogInfo("[4/4] Installing, waiting for completion")
ClickToLeavePage("Button1", "&Finish >", "Static2", "XtremeTuner has been successfully installed", wizard)
LogInfo("Installation automation finished")

; The installer shortens long paths it displays, e.g. "C:\...\some\folder", so only the visible parts are compared
IsSameFolder(displayed, expected) {
    displayed := RTrim(displayed, "\")
    expected := RTrim(expected, "\")
    ellipsis := InStr(displayed, "\...\")
    if !ellipsis {
        return displayed = expected
    }
    head := SubStr(displayed, 1, ellipsis)
    tail := SubStr(displayed, ellipsis + 4)
    return StrLen(expected) >= StrLen(head) + StrLen(tail) - 1
        and SubStr(expected, 1, StrLen(head)) = head
        and SubStr(expected, 1 - StrLen(tail)) = tail
}

; Done when the dialog closes or when the installer shows an error about the path
IsDestinationDialogDone(dialog) {
    return !WinExist(dialog) or WinExist("Install ahk_class #32770")
}
