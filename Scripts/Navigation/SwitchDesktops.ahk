#Requires AutoHotkey v2.0
#SingleInstance Force

; Hold the middle button and press Back/Forward to move between virtual desktops.
; DesktopOverview.ahk decides what the middle button does on its own.
#HotIf GetKeyState("MButton", "P")

*XButton1::Send("^#{Left}")
*XButton2::Send("^#{Right}")

#HotIf
