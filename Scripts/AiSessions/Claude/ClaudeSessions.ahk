#Requires AutoHotkey v2.0

; Reads the Claude Code sessions that ClaudeHook.ahk saves.

AddClaudeSessions(sessions) {
    Loop Files EnvGet("LOCALAPPDATA") "\ClaudePad\*.txt" {
        try {
            session := ReadSessionFile(A_LoopFileFullPath)
            session["id"] := SubStr(A_LoopFileName, 1, -4), session["requests"] := [], session["app"] := "claude"
            session["host"] := Integer(session["host"]), session["active"] := true
            if (!IsSessionRunning(session["pid"])) {
                FileDelete(A_LoopFileFullPath)
                continue
            }
            sessions[session["id"]] := session
        }
    }
}

; Claude Code keeps the name in a file for each running session
GetClaudeSessionName(session) {
    try {
        text := FileRead(EnvGet("USERPROFILE") "\.claude\sessions\" session["pid"] ".json", "UTF-8")
        if (InStr(text, '"' session["id"] '"') && RegExMatch(text, '"name"\s*:\s*"((?:[^"\\]|\\.)+)"', &match))
            return RegExReplace(match[1], "\\(.)", "$1")
    }
    ; Otherwise use the tab title, without its changing symbol
    if (IsTerminalSession(session))
        return RegExReplace(GetSessionTab(session).title, "^[^\w]+")
    return ""
}
