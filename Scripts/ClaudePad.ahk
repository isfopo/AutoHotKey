#Requires AutoHotkey v2.0
#SingleInstance Force

; Shows which Claude Code sessions need you, in a strip at the bottom center of the main monitor.
; Numpad / opens it with every session. Press 1 to 9 to go to one, or / again to close it.
; It also shows the oldest permission request in full: + approves it and - denies it.
; ClaudeHook.ahk supplies the states. The README explains how to connect it to Claude Code.
claudePadOpen := false
claudePadRequest := {path: "", since: 0}  ; The request that + and - answer
SetTimer(UpdateClaudePad, 500)

NumpadDiv::
{
    SetClaudePadOpen(!claudePadOpen)
    KeyWait("NumpadDiv")  ; Ignore key repeat
}

; Numpad 1 to 9 by position, so they work with Num Lock on or off
#HotIf claudePadOpen
SC04F::GoToSessionNumber(1)
SC050::GoToSessionNumber(2)
SC051::GoToSessionNumber(3)
SC04B::GoToSessionNumber(4)
SC04C::GoToSessionNumber(5)
SC04D::GoToSessionNumber(6)
SC047::GoToSessionNumber(7)
SC048::GoToSessionNumber(8)
SC049::GoToSessionNumber(9)
#HotIf claudePadOpen && claudePadRequest.path
NumpadAdd::
NumpadSub::
{
    AnswerRequest(ThisHotkey = "NumpadAdd" ? "allow" : "deny")
    KeyWait(ThisHotkey)  ; Ignore key repeat, so one press never answers two requests
}
#HotIf

SetClaudePadOpen(open) {
    global claudePadOpen := open
    UpdateClaudePad()
}

; Answers the request on screen. ClaudeHook.ahk is waiting for its file to be renamed.
AnswerRequest(answer) {
    ; Ignore a press meant for the request that was here a moment ago
    if (A_TickCount - claudePadRequest.since < 500)
        return
    try
        FileMove(claudePadRequest.path, RegExReplace(claudePadRequest.path, "request$", answer))
    UpdateClaudePad()
    if (!claudePadRequest.path)
        SetClaudePadOpen(false)
}

; --- Sessions ---

; Reads the session files, oldest session first. Each keeps its number until it closes.
GetClaudeSessions() {
    static numbers := Map()
    sorted := ""
    found := Map()
    Loop Files EnvGet("LOCALAPPDATA") "\ClaudePad\*.txt" {
        try {
            session := ReadSessionFile(A_LoopFileFullPath)
            session["id"] := SubStr(A_LoopFileName, 1, -4), session["requests"] := []
            session["claude"] := Integer(session["claude"]), session["host"] := Integer(session["host"])
            if (!IsClaudeRunning(session["claude"])) {
                FileDelete(A_LoopFileFullPath)
                continue
            }
            sorted .= session["started"] " " session["id"] "`n"
            found[session["id"]] := session
        }
    }

    AddRequests(found)

    used := Map()
    for id, slot in numbers.Clone()
        found.Has(id) ? used[slot] := true : numbers.Delete(id)

    sessions := []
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
        sessions.Push(session)
    }
    return sessions
}

; Gives each session its permission requests, oldest first
AddRequests(sessions) {
    requests := Map()
    Loop Files EnvGet("LOCALAPPDATA") "\ClaudePad\*.request" {
        try {
            request := ReadSessionFile(A_LoopFileFullPath)
            if (IsClaudeRunning(request["claude"]))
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
        session["requests"].Push(request)
        if (session["requests"].Length = 1)
            session["state"] := "approval", session["detail"] := request["detail"], session["time"] := request["time"]
    }
}

ReadSessionFile(path) {
    fields := Map("path", path)
    Loop Parse FileRead(path, "UTF-8"), "`n"
        if (split := InStr(A_LoopField, "="))
            fields[SubStr(A_LoopField, 1, split - 1)] := StrReplace(SubStr(A_LoopField, split + 1), Chr(1), "`n")
    return fields
}

; Closing a terminal can end a session without telling the hook
IsClaudeRunning(pid) {
    try
        return ProcessGetName(Integer(pid)) = "claude.exe"
    return false
}

; Sessions that need you and are not already in front of you: requests first, then the longest wait
GetWaitingSessions() {
    waiting := []
    for session in GetClaudeSessions() {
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

IsTerminalSession(session) {
    try
        return ProcessGetName(session["host"]) = "WindowsTerminal.exe"
    return false
}

IsSessionInFront(session) {
    try {
        if (WinGetPID("A") != session["host"])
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
            return  ; The hook has just changed it
        FileAppend(StrReplace(text, "`nstate=" session["state"] "`n", "`nstate=idle`n"), session["path"] ".tmp", "UTF-8-RAW")
        FileMove(session["path"] ".tmp", session["path"], true)
    }
}

; --- Going to a session ---

GoToSessionNumber(number) {
    for session in GetClaudeSessions()
        if (session["number"] = number) {
            SetClaudePadOpen(false)
            GoToSession(session)
            return
        }
}

GoToSession(session) {
    if (IsTerminalSession(session)) {
        tab := GetSessionTab(session)
        if (tab.window) {
            WinActivate(tab.window)
            WinWaitActive(tab.window, , 1)
            SelectTerminalTab(tab.window, session)
            return
        }
    }
    DetectHiddenWindows(true)  ; Include windows on other virtual desktops
    for hwnd in WinGetList("ahk_pid " session["host"]) {
        if (WinGetStyle(hwnd) & 0x10000000 && WinGetTitle(hwnd) != "") {  ; WS_VISIBLE
            WinActivate(hwnd)
            return
        }
    }
}

; Joins the session's console for a moment to read its tab's title and window, or to set the title
GetSessionTab(session, newTitle := "") {
    static GW_OWNER := 4
    static ignoreCtrlC := DllCall("SetConsoleCtrlHandler", "Ptr", 0, "Int", true)
    tab := {title: "", window: 0}
    if (!DllCall("AttachConsole", "UInt", session["claude"]))
        return tab
    title := Buffer(2048, 0)
    DllCall("GetConsoleTitleW", "Ptr", title, "UInt", 1024)
    tab.title := StrGet(title)
    tab.window := DllCall("GetWindow", "Ptr", DllCall("GetConsoleWindow", "Ptr"), "UInt", GW_OWNER, "Ptr")
    if (newTitle != "")
        DllCall("SetConsoleTitleW", "Str", newTitle)
    DllCall("FreeConsole")
    return tab
}

; Finds the tab by its title. If several tabs share it, or it keeps changing, gives the tab
; a title of its own for a moment.
SelectTerminalTab(window, session) {
    marker := "Claude session " session["claude"]
    Loop 8 {
        marked := A_Index > 2
        title := GetSessionTab(session, marked ? marker : "").title
        if (marked) {
            if (A_Index = 3)
                original := title
            Sleep(60)
            title := marker
        }
        matches := SelectOnlyTab(window, title)
        if (matches = 1)
            break
    }
    if (IsSet(original))
        GetSessionTab(session, original)
}

; Selects the tab with this title if there is exactly one. Returns how many there are.
SelectOnlyTab(window, title) {
    static UIA_ControlTypePropertyId := 30003, UIA_TabItemControlTypeId := 50019
    static UIA_SelectionItemPatternId := 10010, TreeScope_Descendants := 4, VT_I4 := 3
    static uia := ComObject("{ff48dba4-60ef-4201-aa87-54103eef594e}", "{30cbe57d-d9d0-452a-ab13-7ac5ac4825ee}")
    matches := 0, root := 0, condition := 0, tabs := 0, match := 0
    try {
        ComCall(6, uia, "Ptr", window, "Ptr*", &root)  ; ElementFromHandle
        value := Buffer(24, 0)
        NumPut("UShort", VT_I4, value), NumPut("Int", UIA_TabItemControlTypeId, value, 8)
        ComCall(23, uia, "Int", UIA_ControlTypePropertyId, "Ptr", value, "Ptr*", &condition)  ; CreatePropertyCondition
        ComCall(6, root, "Int", TreeScope_Descendants, "Ptr", condition, "Ptr*", &tabs)  ; FindAll
        ComCall(3, tabs, "Int*", &count := 0)  ; Length
        Loop count {
            ComCall(4, tabs, "Int", A_Index - 1, "Ptr*", &tab := 0)  ; GetElement
            ComCall(23, tab, "Ptr*", &text := 0)  ; CurrentName
            name := text ? StrGet(text) : ""
            DllCall("oleaut32\SysFreeString", "Ptr", text)
            if (name == title && ++matches = 1)
                match := tab
            else
                ObjRelease(tab)
        }
        if (matches = 1) {
            ComCall(16, match, "Int", UIA_SelectionItemPatternId, "Ptr*", &pattern := 0)  ; GetCurrentPattern
            ComCall(3, pattern, "HRESULT")  ; Select
            ObjRelease(pattern)
        }
    }
    for pointer in [root, condition, tabs, match]
        if (pointer)
            ObjRelease(pointer)
    return matches
}

; --- The strip ---

UpdateClaudePad() {
    global claudePadRequest
    static strip := 0, shown := ""
    waiting := GetWaitingSessions()
    sessions := claudePadOpen ? GetClaudeSessions() : waiting

    ; Only an open strip shows a request in full, so only then can it be answered
    oldest := claudePadOpen ? GetOldestRequest(sessions) : 0
    path := oldest ? oldest["path"] : ""
    if (path != claudePadRequest.path)
        claudePadRequest := {path: path, since: A_TickCount}

    rows := []
    contents := claudePadOpen path "`n"
    for session in sessions {
        row := DescribeSession(session)
        rows.Push(row)
        contents .= row.number "|" row.name "|" row.text "`n"
    }
    if (contents = shown)
        return
    shown := contents

    previous := strip, strip := 0
    if (rows.Length || claudePadOpen)
        strip := BuildClaudeStrip(rows, oldest)
    if (previous)
        previous.Destroy()
}

; Leaves out those that ClaudeHook.ahk is not waiting on, such as a question with choices or a command too long to show
GetOldestRequest(sessions) {
    oldest := 0
    for session in sessions {
        for request in session["requests"] {
            if (!ProcessExist(Integer(request["hook"])) || (oldest && request["time"] >= oldest["time"]))
                continue
            oldest := request
            oldest["number"] := session["number"]
        }
    }
    return oldest
}

DescribeSession(session) {
    static colors := Map("approval", "FFD43B", "working", "89B4FA", "finished", "A6E3A1", "error", "F38BA8", "idle", "7F849C")
    static labels := Map("approval", "needs you", "working", "working", "finished", "finished", "error", "stopped by an error", "idle", "idle")
    state := session["state"]
    text := state = "approval" && session["detail"] ? session["detail"] : labels[state]
    ; The tab title says what the conversation is about. Leave out its changing symbol.
    if (claudePadOpen && state != "approval" && IsTerminalSession(session)) {
        topic := RegExReplace(GetSessionTab(session).title, "^[^\w]+")
        if (topic != "")
            text .= ": " topic
    }
    more := session["requests"].Length > 1 ? " (+" session["requests"].Length - 1 " more)" : ""
    if (StrLen(text more) > 60)
        text := SubStr(text, 1, 57 - StrLen(more)) "..."
    text .= more
    name := session["name"]
    if (StrLen(name) > 32)
        name := SubStr(name, 1, 29) "..."
    return {number: session["number"], name: name, text: text, color: colors[state]}
}

BuildClaudeStrip(rows, request := 0) {
    ; E0x20 lets clicks pass through
    strip := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x20", "Claude sessions")
    strip.BackColor := "1E1E2E"
    strip.MarginX := 16, strip.MarginY := 12
    if (!rows.Length) {
        strip.SetFont("s10 norm cCDD6F4", "Segoe UI")
        strip.AddText("x16 y12", "No Claude sessions yet")
    }
    for row in rows {
        y := 12 + (A_Index - 1) * 24
        strip.SetFont("s10 bold cFFFFFF", "Segoe UI")
        strip.AddText("x16 y" y " w20", row.number)
        strip.SetFont("s14 norm c" row.color, "Segoe UI")
        strip.AddText("x34 y" (y - 5) " w18", "●")
        strip.SetFont("s10 bold cFFFFFF", "Segoe UI")
        strip.AddText("x56 y" y " w250 0x80", row.name)  ; SS_NOPREFIX, so & is shown
        strip.SetFont("s10 norm c" row.color, "Segoe UI")
        strip.AddText("x316 y" y " w400 0x80", row.text)
    }
    if (claudePadOpen && rows.Length) {
        y := 16 + rows.Length * 24
        keys := "1 to 9: go to session     /: close"
        if (request) {
            strip.SetFont("s10 bold cFFD43B", "Segoe UI")
            strip.AddText("x56 y" (y + 4), "Request from session " request["number"])
            strip.SetFont("s10 norm cFFFFFF", "Consolas")
            box := strip.AddText("x56 y" (y + 28) " w660 0x80", request["full"])
            box.GetPos(, &boxTop, , &boxHeight)
            y := boxTop + boxHeight + 10
            keys := "+: approve     -: deny     " keys
        }
        strip.SetFont("s9 norm c7F849C", "Segoe UI")
        strip.AddText("x56 y" y, keys)
    }
    strip.Show("Hide AutoSize")
    WinGetPos(, , &width, &height, strip.Hwnd)
    MonitorGetWorkArea(MonitorGetPrimary(), &left, , &right, &bottom)
    strip.Show("NoActivate x" (left + (right - left - width) // 2) " y" (bottom - height - 16))
    return strip
}
