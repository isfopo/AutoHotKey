#Requires AutoHotkey v2.0
#SingleInstance Force

; Runs all scripts in one process. Each can still be run on its own instead.
; OverrideVolumeControls goes last: its #HotIf and #InputLevel are never reset,
; so they would carry over into anything included after it.
#Include SwitchDesktops.ahk
#Include OverrideVolumeControls.ahk
