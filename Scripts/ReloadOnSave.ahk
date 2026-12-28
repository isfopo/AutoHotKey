#Requires AutoHotkey v2.0
#SingleInstance Force

; Reload when any .ahk file in the running script's folder or its subfolders changes.
; If a saved file has a syntax error, AutoHotkey shows it and the old version keeps running.
CheckForScriptChanges()
SetTimer(CheckForScriptChanges, 1000)

CheckForScriptChanges() {
    static loaded := GetScriptSnapshot(), previous := loaded
    current := GetScriptSnapshot()

    ; Wait until nothing has changed for one check, so a group of saves reloads once
    if (current != previous) {
        previous := current
        return
    }
    if (current != loaded) {
        loaded := current
        Reload()
    }
}

GetScriptSnapshot() {
    snapshot := ""
    Loop Files A_ScriptDir "\*.ahk", "R"
        snapshot .= A_LoopFilePath "|" A_LoopFileTimeModified "|" A_LoopFileSize "`n"
    return snapshot
}
