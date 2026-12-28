#Requires AutoHotkey v2.0
#SingleInstance Force

; Tap the middle button to open the virtual desktop overview (Task View).
; Middle-drag still reaches the app, and nothing opens after a long hold or if
; another hotkey (such as middle + Back/Forward) was used during the press.
; Ctrl, Shift or Alt + middle click is not intercepted, so it reaches the app.
MButton::
{
    static MaxTapMs := 500, DragPixels := 5

    CoordMode("Mouse", "Screen")
    MouseGetPos(&startX, &startY)
    startTime := A_TickCount

    while GetKeyState("MButton", "P") {
        MouseGetPos(&x, &y)
        if (Abs(x - startX) > DragPixels || Abs(y - startY) > DragPixels) {
            Send("{MButton down}")
            KeyWait("MButton")
            Send("{MButton up}")
            return
        }
        Sleep(10)
    }

    ; A_ThisHotkey changes if another hotkey ran while the button was held
    if (A_ThisHotkey = ThisHotkey && A_TickCount - startTime <= MaxTapMs)
        Send("#{Tab}")
}
