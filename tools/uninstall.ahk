#Include %A_ScriptDir%
#Include utils.ahk

uninstaller := "XtremeTuner ahk_exe UNWISE.EXE"

; First screen, select "Custom"
WaitForPage("Static10", "Select Uninstall Method", uninstaller)
WinGet, TargetPid, PID, %uninstaller%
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
        Fail("unexpected page '" page "'")
    }
    ClickUntil("Button4", "Select &All", uninstaller, Func("IsAllSelected").Bind("ListBox1", uninstaller))
    ClickToLeavePage("Button1", "&Next >", "Static10", page, uninstaller)
}

; Uninstallation starts after clicking Finish. Then the uninstaller closes itself.
ClickUntil("Button1", "&Finish", uninstaller, Func("IsFinishClicked").Bind(uninstaller))

; Wait until a page with Next or Finish button is ready. Returns page title.
WaitForWizardPage(windowName) {
    start := A_TickCount
    while !(IsButtonReady("Button1", "&Next >", windowName) or IsButtonReady("Button1", "&Finish", windowName)) {
        if (A_TickCount - start > WaitTimeoutMs) {
            Fail("timed out waiting for next page in '" windowName "'")
        }
        Sleep, 100
    }
    return GetControlText("Static10", windowName)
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
