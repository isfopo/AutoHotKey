#Requires AutoHotkey v2.0

; Closes the open strip on any key or click that has no use in it. It still reaches the active app,
; except Esc, which would interrupt a session. Only one strip is open at a time.
closeOpenStrip := 0  ; Closes the strip that is open now

WatchForClose(close) {
    global closeOpenStrip
    if (closeOpenStrip)
        closeOpenStrip()
    closeOpenStrip := close
    WasPressed()  ; Forget earlier clicks
    GetCloseKeys().Start()
    SetTimer(CloseOnPress, 20)
}

StopWatchingForClose() {
    global closeOpenStrip := 0
    GetCloseKeys().Stop()
    SetTimer(CloseOnPress, 0)
}

GetCloseKeys() {
    static keys := 0
    if (!keys) {
        keys := InputHook("L0 V")
        keys.KeyOpt("{All}", "+N")
        keys.KeyOpt("{Escape}", "-V +S")
        keys.KeyOpt("{LShift}{RShift}", "-N")  ; For Shift and +
        keys.OnKeyDown := (*) => CloseOpenStripNow()
    }
    return keys
}

CloseOnPress() {
    if (WasPressed())
        CloseOpenStripNow()
}

CloseOpenStripNow() {
    if (closeOpenStrip)
        closeOpenStrip()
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
