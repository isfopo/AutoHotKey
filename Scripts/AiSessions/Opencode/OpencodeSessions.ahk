#Requires AutoHotkey v2.0

; Reads the opencode sessions that OpencodePad.js saves, and asks it to show one.

; Every opencode window in a folder has the same sessions, so use the window that shows it, if any
AddOpencodeSessions(sessions) {
    Loop Files EnvGet("LOCALAPPDATA") "\ClaudePad\*.opencode" {
        try {
            session := ReadSessionFile(A_LoopFileFullPath)
            id := StrSplit(A_LoopFileName, ".")[1]
            session["id"] := id, session["requests"] := [], session["app"] := "opencode"
            session["active"] := Integer(session["active"])
            if (!IsSessionRunning(session["pid"])) {
                FileDelete(A_LoopFileFullPath)
                continue
            }
            if (!session["host"] := GetHost(session["pid"]))
                continue
            if (sessions.Has(id)) {
                other := sessions[id]
                started := Min(session["started"], other["started"])
                if (session["active"] && !other["active"])
                    sessions[id] := session
                sessions[id]["started"] := started
            } else
                sessions[id] := session
        }
    }
}

; Asks OpencodePad.js to show the session in its window, and waits until it has
ShowOpencodeSession(session) {
    path := EnvGet("LOCALAPPDATA") "\ClaudePad\" session["pid"] ".go"
    try {
        FileAppend(session["id"], path ".tmp", "UTF-8-RAW")
        FileMove(path ".tmp", path, true)
        Loop 20 {
            Sleep(50)
            if (!FileExist(path))
                break
        }
        Sleep(100)  ; Let the tab title change
    }
}
