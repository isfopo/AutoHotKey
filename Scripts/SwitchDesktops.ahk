#Requires AutoHotkey v2.0
#SingleInstance Force

; Hold the middle button and press Back/Forward to move between virtual desktops.
; The middle button itself is passed through, so normal clicks and drags still work.
#HotIf GetKeyState("MButton", "P")

*XButton1::Send("^#{Left}")
*XButton2::Send("^#{Right}")

#HotIf
