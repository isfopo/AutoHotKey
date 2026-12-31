#Requires AutoHotkey v2.0
#SingleInstance Force

; Runs all scripts in one process. Each one included here can still be run on its own instead.
; ReloadOnSave goes first, so an error while another script starts cannot stop it.
; OverrideVolumeControls goes last: its #HotIf and #InputLevel are never reset,
; so they would carry over into anything included after it.
#Include Scripts\ReloadOnSave.ahk
#Include Scripts\Navigation\SwitchDesktops.ahk
#Include Scripts\Navigation\TiltDesktops.ahk
#Include Scripts\Navigation\DesktopOverview.ahk
#Include Scripts\Navigation\DragWindows.ahk
#Include Scripts\Navigation\CapsLockShortcuts.ahk
#Include Scripts\CheatSheet.ahk
#Include Scripts\AiSessions\SessionPad.ahk
#Include Scripts\Thoughts\ThoughtPad.ahk
#Include Scripts\Volume\OverrideVolumeControls.ahk
