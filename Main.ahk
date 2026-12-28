#Requires AutoHotkey v2.0
#SingleInstance Force

; Runs all scripts in one process. Each can still be run on its own instead.
; OverrideVolumeControls goes last: its #HotIf and #InputLevel are never reset,
; so they would carry over into anything included after it.
#Include Scripts\SwitchDesktops.ahk
#Include Scripts\TiltDesktops.ahk
#Include Scripts\DesktopOverview.ahk
#Include Scripts\ReloadOnSave.ahk
#Include Scripts\OverrideVolumeControls.ahk
