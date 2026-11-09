#Include %A_ScriptDir%
#Include utils.ahk

; Parse arguments
installPath := ""
if A_Args.Length() >= 1 {
    installPath := A_Args[1]
}

; The installer also shows a progress window titled "XtremeTuner", so match on window class
wizard := "XtremeTuner ahk_class GLBSWizard"

; First screen, welcome
WaitForPage("Static2", "Welcome to XtremeTuner Setup", wizard)
WinGet, TargetPid, PID, %wizard%
ClickToLeavePage("Button1", "&Next >", "Static2", "Welcome to XtremeTuner Setup", wizard)

; Second screen, select installation path and click Next
WaitForPage("Static2", "Setup will install XtremeTuner in the following folder", wizard)
if installPath {
    dialog := "Select Destination Directory ahk_class #32770"
    ClickUntil("Button5", "B&rowse...", wizard, Func("WinExist").Bind(dialog))
    WaitForButton("Button1", "OK", dialog)
    ControlSetText, Edit1, %installPath%, %dialog%
    ClickUntil("Button1", "OK", dialog, Func("IsDestinationDialogDone").Bind(dialog))
    if WinExist(dialog) {
        Fail("installer rejected installation path " installPath)
    }
    if (RTrim(GetControlText("Static3", wizard), "\") != RTrim(installPath, "\")) {
        Fail("installer did not accept installation path " installPath)
    }
}
ClickToLeavePage("Button1", "&Next >", "Static2", "Setup will install XtremeTuner in the following folder", wizard)

; Third screen, click Next and start installation
ClickToLeavePage("Button1", "&Next >", "Static2", "You are now ready to install XtremeTuner", wizard)

; Wait for installation to end and click Finish
ClickToLeavePage("Button1", "&Finish >", "Static2", "XtremeTuner has been successfully installed", wizard)

; Done when the dialog closes or when the installer shows an error about the path
IsDestinationDialogDone(dialog) {
    return !WinExist(dialog) or WinExist("Install ahk_class #32770")
}
