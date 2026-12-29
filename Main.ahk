#Requires AutoHotkey v2.0
#SingleInstance Force

; Runs all scripts in one process. Each can still be run on its own instead.
; ReloadOnSave goes first, so an error while another script starts cannot stop it.
; OverrideVolumeControls goes last: its #HotIf and #InputLevel are never reset,
; so they would carry over into anything included after it.
#Include Scripts\ReloadOnSave.ahk
#Include Scripts\SwitchDesktops.ahk
#Include Scripts\TiltDesktops.ahk
#Include Scripts\DesktopOverview.ahk
#Include Scripts\DragWindows.ahk
#Include Scripts\CapsLockShortcuts.ahk
#Include Scripts\CheatSheet.ahk
#Include Scripts\ClaudePad.ahk
#Include Scripts\OverrideVolumeControls.ahk
