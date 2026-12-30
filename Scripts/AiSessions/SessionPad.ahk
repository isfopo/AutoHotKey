#Requires AutoHotkey v2.0
#SingleInstance Force

; Shows which Claude Code and opencode sessions need you, in a strip at the bottom center of the main monitor.
; Numpad / opens it with every session. Press 1 to 9 to go to one, or any other key or click to close it.
; It also shows the oldest permission request in full: + approves it, Shift and + always
; allows requests like it, and - denies it.
; ClaudeHook.ahk and OpencodePad.js supply the states. The README explains how to connect them.
sessionPadOpen := false
sessionPadRequest := {path: "", since: 0}  ; The request that + and - answer
sessionPadNotice := {text: "", color: "", until: 0}  ; Confirms the last answer for a moment
SetTimer(UpdateSessionStrip, 500)

#Include Sessions.ahk
#Include GoToSession.ahk
#Include SessionStrip.ahk
#Include Claude\ClaudeSessions.ahk
#Include Opencode\OpencodeSessions.ahk

NumpadDiv::
{
    SetSessionPadOpen(!sessionPadOpen)
    KeyWait("NumpadDiv")  ; Ignore key repeat
}

; Numpad 1 to 9 by position, so they work with Num Lock on or off
#HotIf sessionPadOpen
SC04F::GoToSessionNumber(1)
SC050::GoToSessionNumber(2)
SC051::GoToSessionNumber(3)
SC04B::GoToSessionNumber(4)
SC04C::GoToSessionNumber(5)
SC04D::GoToSessionNumber(6)
SC047::GoToSessionNumber(7)
SC048::GoToSessionNumber(8)
SC049::GoToSessionNumber(9)
#HotIf sessionPadOpen && sessionPadRequest.path
NumpadAdd::
+NumpadAdd::
NumpadSub::
{
    static answers := Map("NumpadAdd", "allow", "+NumpadAdd", "always", "NumpadSub", "deny")
    AnswerRequest(answers[ThisHotkey])
    KeyWait(LTrim(ThisHotkey, "+"))  ; Ignore key repeat, so one press never answers two requests
}
#HotIf

SetSessionPadOpen(open) {
    global sessionPadOpen := open
    WatchForClose(open)
    UpdateSessionStrip()
}

; Closes the strip on any key or click that has no use in it. It still reaches the active app,
; except Esc, which would interrupt a session.
WatchForClose(watch) {
    static keys := 0
    if (!keys) {
        keys := InputHook("L0 V")
        keys.KeyOpt("{All}", "+N")
        keys.KeyOpt("{Escape}", "-V +S")
        keys.KeyOpt("{LShift}{RShift}", "-N")  ; For Shift and +
        keys.OnKeyDown := (*) => SetSessionPadOpen(false)
    }
    if (watch) {
        WasPressed()  ; Forget earlier clicks
        keys.Start()
    } else
        keys.Stop()
    SetTimer(CloseOnPress, watch ? 20 : 0)
}

CloseOnPress() {
    if (WasPressed())
        SetSessionPadOpen(false)
}

; Checks what InputHook cannot see: the mouse, and Caps Lock, which is a hotkey.
; This does not use hotkeys, because they would replace those of the other scripts.
WasPressed() {
    static buttons := Map("LButton", 1, "RButton", 2, "MButton", 4, "XButton1", 5, "XButton2", 6)
    pressed := GetKeyState("CapsLock", "P")
    for button, code in buttons
        if (DllCall("GetAsyncKeyState", "Int", code, "Short") || GetKeyState(button, "P"))  ; Also catches a quick click since the last check
            pressed := true
    return pressed
}

GoToSessionNumber(number) {
    for session in GetSessions()
        if (session["number"] = number) {
            SetSessionPadOpen(false)
            GoToSession(session)
            return
        }
    SetSessionPadOpen(false)
}

; Answers the request on screen. ClaudeHook.ahk or OpencodePad.js is waiting for its file to be renamed.
AnswerRequest(answer) {
    request := sessionPadRequest
    ; Ignore a press meant for the request that was here a moment ago
    if (A_TickCount - request.since < 500)
        return
    if (answer = "always" && !request.always) {
        ShowNotice("This one can't always be allowed. Press + to approve it once.", "FFD43B")
        UpdateSessionStrip()
        return
    }
    try {
        FileMove(request.path, RegExReplace(request.path, "request$", answer))
        if (answer = "allow")
            ShowNotice("✓  Approved: " request.text, "A6E3A1")
        else if (answer = "always")
            ShowNotice("✓  Always allowed: " request.always, "A6E3A1")
        else
            ShowNotice("✕  Denied: " request.text, "F38BA8")
    } catch
        ShowNotice("Already answered: " request.text, "7F849C")
    UpdateSessionStrip()
    if (!sessionPadRequest.path)
        SetSessionPadOpen(false)
}

ShowNotice(text, color) {
    global sessionPadNotice
    text := RegExReplace(text, "\s*\n\s*", " ")
    if (StrLen(text) > 90)
        text := SubStr(text, 1, 87) "..."
    sessionPadNotice := {text: text, color: color, until: A_TickCount + 1500}
}
