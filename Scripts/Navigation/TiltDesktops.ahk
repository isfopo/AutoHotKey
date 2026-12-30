#Requires AutoHotkey v2.0
#SingleInstance Force

; Tilt the wheel to switch virtual desktops.
; Hold middle button to tilt-scroll horizontally instead of switching desktops
WheelLeft::GetKeyState("MButton", "P") ? Send("{WheelLeft}") : Send("^#{Left}")
WheelRight::GetKeyState("MButton", "P") ? Send("{WheelRight}") : Send("^#{Right}")
