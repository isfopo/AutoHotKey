#Requires AutoHotkey v2.0

; Reads the sessions of every AI tool, and works out which of them need you. To support another
; tool, add its folder, and call it from GetSessions, GetSessionName and IsSessionRunning.

; Reads the session files, in order of number. Each session keeps its number until it closes.
GetSessions() {
    static numbers := Map()
    found := Map()
    AddClaudeSessions(found)
    AddOpencodeSessions(found)
    AddRequests(found)

    sorted := ""
    for id, session in found
        sorted .= session["started"] " " id "`n"

    used := Map()
    for id, slot in numbers.Clone()
        found.Has(id) ? used[slot] := true : numbers.Delete(id)

    numbered := Map()  ; A Map goes through its numbers in order
    Loop Parse Sort(RTrim(sorted, "`n")), "`n" {
        if (!A_LoopField)
            continue
        session := found[StrSplit(A_LoopField, " ")[2]]
        if (!numbers.Has(session["id"])) {
            slot := 1
            while (used.Has(slot))
                slot++
            numbers[session["id"]] := slot, used[slot] := true
        }
        session["number"] := numbers[session["id"]]
        numbered[session["number"]] := session
    }
    sessions := []
    for slot, session in numbered
        sessions.Push(session)
    return sessions
}

; Gives each session its permission requests, oldest first
AddRequests(sessions) {
    requests := Map()
    Loop Files EnvGet("LOCALAPPDATA") "\ClaudePad\*.request" {
        try {
            request := ReadSessionFile(A_LoopFileFullPath)
            if (IsSessionRunning(request["pid"]))
                requests[request["time"] " " A_LoopFileName] := request
            else
                FileDelete(A_LoopFileFullPath)
        }
    }
    for name, request in requests {  ; A Map goes through its names in order
        id := StrSplit(StrSplit(name, " ")[2], ".")[1]
        if (!sessions.Has(id))
            continue
        session := sessions[id]
        if (session["app"] = "opencode" && request["pid"] != session["pid"])
            continue  ; The same request, from another window
        session["requests"].Push(request)
        if (session["requests"].Length = 1)
            session["state"] := "approval", session["detail"] := request["detail"], session["time"] := request["time"]
    }
}

; Leaves out those that cannot be answered here, such as a question with choices or a command too long to show
GetOldestRequest(sessions) {
    oldest := 0
    for session in sessions {
        for request in session["requests"] {
            hook := Integer(request["hook"])
            if (!hook || !ProcessExist(hook) || (oldest && request["time"] >= oldest["time"]))
                continue
            oldest := request
            oldest["from"] := session["number"] ": " session["name"] ", " GetSessionName(session)
        }
    }
    return oldest
}

ReadSessionFile(path) {
    fields := Map("path", path)
    Loop Parse FileRead(path, "UTF-8"), "`n"
        if (split := InStr(A_LoopField, "="))
            fields[SubStr(A_LoopField, 1, split - 1)] := StrReplace(SubStr(A_LoopField, split + 1), Chr(1), "`n")
    fields["pid"] := Integer(fields["claude"])  ; Of the program that runs the session, whichever it is
    return fields
}

; Closing a terminal can end a session without removing its files
IsSessionRunning(pid) {
    try
        return ProcessGetName(pid) ~= "i)^(claude|opencode)\.exe$"
    return false
}

; What the conversation is about
GetSessionName(session) {
    name := session["app"] = "opencode" ? session["topic"] : GetClaudeSessionName(session)
    return name || "New session"
}

; Sessions that need you and are not already in front of you: requests first, then the longest wait
GetWaitingSessions(sessions) {
    waiting := []
    for session in sessions {
        if (!InStr("approval,finished,error", session["state"]))
            continue
        if (IsSessionInFront(session)) {
            MarkSessionViewed(session)
            ; Other apps do not show which session is open, so keep showing their requests
            if (session["state"] != "approval" || IsTerminalSession(session))
                continue
        }
        place := waiting.Length + 1
        while (place > 1 && GetWaitOrder(session) < GetWaitOrder(waiting[place - 1]))
            place--
        waiting.InsertAt(place, session)
    }
    return waiting
}

GetWaitOrder(session) {
    return (session["state"] = "approval" ? 0 : 1) * 10 ** 14 + session["time"]
}

IsSessionInFront(session) {
    try {
        if (WinGetPID("A") != session["host"] || !session["active"])
            return false
        return !IsTerminalSession(session) || WinGetTitle("A") == GetSessionTab(session).title
    }
    return false
}

; Once seen, a finished session is just idle. A request stays, because it still needs an answer.
MarkSessionViewed(session) {
    if (session["state"] = "approval")
        return
    try {
        text := FileRead(session["path"], "UTF-8")
        if (!InStr(text, "`ntime=" session["time"] "`n"))
            return  ; It has just changed
        FileAppend(StrReplace(text, "`nstate=" session["state"] "`n", "`nstate=idle`n"), session["path"] ".tmp", "UTF-8-RAW")
        FileMove(session["path"] ".tmp", session["path"], true)
        session["state"] := "idle"
    }
}
