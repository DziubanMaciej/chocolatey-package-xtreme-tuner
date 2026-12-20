#Include %A_ScriptDir%
#Include utils.ahk

; Arguments: <log file> <uninstaller executable name>
TargetProcessName := "UNWISE.EXE"
if A_Args.Length() >= 1 {
    LogFile := A_Args[1]
}
if A_Args.Length() >= 2 {
    TargetProcessName := A_Args[2]
}
LogInfo("Uninstallation automation started (AutoHotkey " A_AhkVersion ", admin=" A_IsAdmin ", uninstaller=" TargetProcessName ")")

uninstaller := "XtremeTuner ahk_exe " TargetProcessName

; First screen, select "Custom"
LogInfo("Waiting for uninstaller window")
WaitForPage("Static10", "Select Uninstall Method", uninstaller)
WinGet, TargetPid, PID, %uninstaller%
LogInfo("Uninstaller window found (pid " TargetPid ")")
LogInfo("Page 'Select Uninstall Method': selecting Custom")
ClickUntil("Button7", "&Custom", uninstaller, Func("IsChecked").Bind("Button7", uninstaller))
ClickToLeavePage("Button1", "&Next >", "Static10", "Select Uninstall Method", uninstaller)

; Then there is a varying number of "Select ... to Remove" screens, depending on what is left on the system.
; Click "Select All" and then Next in all of them. The last screen performs uninstallation.
Loop {
    page := WaitForWizardPage(uninstaller)
    if (page == "Perform Uninstall") {
        break
    }
    if !RegExMatch(page, "^Select .* to Remove$") {
        Fail("Unexpected page '" page "'")
    }
    LogInfo("Page '" page "': selecting all items")
    ClickUntil("Button4", "Select &All", uninstaller, Func("IsAllSelected").Bind("ListBox1", uninstaller))
    ClickToLeavePage("Button1", "&Next >", "Static10", page, uninstaller)
}

; Uninstallation starts after clicking Finish. Then the uninstaller closes itself.
LogInfo("Page 'Perform Uninstall': starting uninstallation")
ClickUntil("Button1", "&Finish", uninstaller, Func("IsFinishClicked").Bind(uninstaller))
LogInfo("Uninstallation automation finished")

; Wait until a page with Next or Finish button is ready. Returns page title.
WaitForWizardPage(windowName) {
    WaitUntil("next page", Func("IsWizardPageReady").Bind(windowName))
    return GetControlText("Static10", windowName)
}
IsWizardPageReady(windowName) {
    return IsButtonReady("Button1", "&Next >", windowName) or IsButtonReady("Button1", "&Finish", windowName)
}

IsChecked(controlName, windowName) {
    ControlGet, isChecked, Checked,, %controlName%, %windowName%
    return !ErrorLevel and isChecked
}

IsAllSelected(controlName, windowName) {
    SendMessage, 0x018B, 0, 0, %controlName%, %windowName%  ; LB_GETCOUNT
    count := ErrorLevel
    SendMessage, 0x0190, 0, 0, %controlName%, %windowName%  ; LB_GETSELCOUNT
    return count != "FAIL" and ErrorLevel == count
}

IsFinishClicked(windowName) {
    return !WinExist(windowName) or !IsButtonReady("Button1", "&Finish", windowName)
}
