#Requires AutoHotkey v2.0
#SingleInstance Force

; Shows which Claude Code and opencode sessions need you, in a strip at the bottom center of the main monitor.
; Numpad / opens it with every session. Press 1 to 9 to go to one, or any other key or click to close it.
; It also shows the oldest permission request in full: + approves it, Shift and + always
; allows requests like it, and - denies it.
; ClaudeHook.ahk and OpencodePad.js supply the states. The README explains how to connect them.
claudePadOpen := false
claudePadRequest := {path: "", since: 0}  ; The request that + and - answer
claudePadNotice := {text: "", color: "", until: 0}  ; Confirms the last answer for a moment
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
+NumpadAdd::
NumpadSub::
{
    static answers := Map("NumpadAdd", "allow", "+NumpadAdd", "always", "NumpadSub", "deny")
    AnswerRequest(answers[ThisHotkey])
    KeyWait(LTrim(ThisHotkey, "+"))  ; Ignore key repeat, so one press never answers two requests
}
#HotIf

SetClaudePadOpen(open) {
    global claudePadOpen := open
    WatchForClose(open)
    UpdateClaudePad()
}

; Closes the strip on any key or click that has no use in it. It still reaches the active app,
; except Esc, which would interrupt a session.
WatchForClose(watch) {
    static keys := 0
    if (!keys) {
        keys := InputHook("L0 V")
        keys.KeyOpt("{All}", "+N")
        keys.KeyOpt("{Escape}", "-V +S")
        keys.KeyOpt("{LShift}{RShift}", "-N")  ; For Shift and +
        keys.OnKeyDown := (*) => SetClaudePadOpen(false)
    }
    if (watch) {
        WasPressed()  ; Forget earlier clicks
        keys.Start()
    } else
        keys.Stop()
    SetTimer(CloseOnPress, watch ? 20 : 0)
}

CloseOnPress() {
    if (WasPressed())
        SetClaudePadOpen(false)
}

; Checks what InputHook cannot see: the mouse, and Caps Lock, which is a hotkey.
; This does not use hotkeys, because they would replace those of the other scripts.
WasPressed() {
    static buttons := Map("LButton", 1, "RButton", 2, "MButton", 4, "XButton1", 5, "XButton2", 6)
    pressed := GetKeyState("CapsLock", "P")
    for button, code in buttons
        if (DllCall("GetAsyncKeyState", "Int", code, "Short") || GetKeyState(button, "P"))  ; Also catches a quick click since the last check
            pressed := true
    return pressed
}

; Answers the request on screen. ClaudeHook.ahk or OpencodePad.js is waiting for its file to be renamed.
AnswerRequest(answer) {
    request := claudePadRequest
    ; Ignore a press meant for the request that was here a moment ago
    if (A_TickCount - request.since < 500)
        return
    if (answer = "always" && !request.always) {
        ShowNotice("This one can't always be allowed. Press + to approve it once.", "FFD43B")
        UpdateClaudePad()
        return
    }
    try {
        FileMove(request.path, RegExReplace(request.path, "request$", answer))
        if (answer = "allow")
            ShowNotice("✓  Approved: " request.text, "A6E3A1")
        else if (answer = "always")
            ShowNotice("✓  Always allowed: " request.always, "A6E3A1")
        else
            ShowNotice("✕  Denied: " request.text, "F38BA8")
    } catch
        ShowNotice("Already answered: " request.text, "7F849C")
    UpdateClaudePad()
    if (!claudePadRequest.path)
        SetClaudePadOpen(false)
}

ShowNotice(text, color) {
    global claudePadNotice
    text := RegExReplace(text, "\s*\n\s*", " ")
    if (StrLen(text) > 90)
        text := SubStr(text, 1, 87) "..."
    claudePadNotice := {text: text, color: color, until: A_TickCount + 1500}
}

; --- Sessions ---

; Reads the session files, in order of number. Each session keeps its number until it closes.
GetClaudeSessions() {
    static numbers := Map()
    found := Map()
    Loop Files EnvGet("LOCALAPPDATA") "\ClaudePad\*.txt" {
        try {
            session := ReadSessionFile(A_LoopFileFullPath)
            session["id"] := SubStr(A_LoopFileName, 1, -4), session["requests"] := [], session["app"] := "claude"
            session["claude"] := Integer(session["claude"]), session["host"] := Integer(session["host"])
            if (!IsClaudeRunning(session["claude"])) {
                FileDelete(A_LoopFileFullPath)
                continue
            }
            found[session["id"]] := session
        }
    }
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

; Every opencode window in a folder has the same sessions, so use the window that shows it, if any
AddOpencodeSessions(sessions) {
    Loop Files EnvGet("LOCALAPPDATA") "\ClaudePad\*.opencode" {
        try {
            session := ReadSessionFile(A_LoopFileFullPath)
            id := StrSplit(A_LoopFileName, ".")[1]
            session["id"] := id, session["requests"] := [], session["app"] := "opencode"
            session["claude"] := Integer(session["claude"]), session["active"] := Integer(session["active"])
            if (!IsClaudeRunning(session["claude"])) {
                FileDelete(A_LoopFileFullPath)
                continue
            }
            if (!session["host"] := GetHost(session["claude"]))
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

; Finds the app whose window this program is in
GetHost(pid) {
    static WS_VISIBLE := 0x10000000
    static hosts := Map()
    if (hosts.Has(pid) && ProcessExist(hosts[pid]))
        return hosts[pid]
    DetectHiddenWindows(true)  ; Include windows on other virtual desktops
    try {
        if (window := GetSessionTab(Map("claude", pid)).window)
            return hosts[pid] := WinGetPID(window)
        parent := pid
        Loop 12 {
            for hwnd in WinGetList("ahk_pid " parent)
                if (WinGetStyle(hwnd) & WS_VISIBLE && WinGetTitle(hwnd) != "")
                    return hosts[pid] := parent
            parent := ProcessGetParent(parent)
        }
    }
    return 0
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
        if (session["app"] = "opencode" && request["claude"] != session["claude"])
            continue  ; The same request, from another window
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

; Closing a terminal can end a session without removing its files
IsClaudeRunning(pid) {
    try
        return ProcessGetName(Integer(pid)) ~= "i)^(claude|opencode)\.exe$"
    return false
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

IsTerminalSession(session) {
    try
        return ProcessGetName(session["host"]) = "WindowsTerminal.exe"
    return false
}

IsSessionInFront(session) {
    try {
        if (WinGetPID("A") != session["host"] || (session["app"] = "opencode" && !session["active"]))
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

; --- Going to a session ---

GoToSessionNumber(number) {
    for session in GetClaudeSessions()
        if (session["number"] = number) {
            SetClaudePadOpen(false)
            GoToSession(session)
            return
        }
    SetClaudePadOpen(false)
}

GoToSession(session) {
    if (session["app"] = "opencode" && !session["active"])
        SwitchOpencodeSession(session)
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

; Asks OpencodePad.js to show the session in its window, and waits until it has
SwitchOpencodeSession(session) {
    path := EnvGet("LOCALAPPDATA") "\ClaudePad\" session["claude"] ".go"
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
    sessions := GetClaudeSessions()
    apps := Map()
    for session in sessions
        apps[session["app"]] := true
    waiting := GetWaitingSessions(sessions)
    if (!claudePadOpen)
        sessions := waiting

    ; Only an open strip shows a request in full, so only then can it be answered
    oldest := claudePadOpen ? GetOldestRequest(sessions) : 0
    path := oldest ? oldest["path"] : ""
    if (path != claudePadRequest.path)
        claudePadRequest := {path: path, since: A_TickCount, text: oldest ? oldest["full"] : "", always: oldest ? oldest.Get("always", "") : ""}

    notice := A_TickCount < claudePadNotice.until ? claudePadNotice : 0
    rows := []
    contents := claudePadOpen path "|" (notice ? notice.text : "") "|" apps.Count "`n"
    for session in sessions {
        row := DescribeSession(session, path)
        rows.Push(row)
        contents .= row.number "|" row.status "|" row.project "|" row.name "|" row.app "|" row.detail "`n"
    }
    if (contents = shown)
        return
    shown := contents

    previous := strip, strip := 0
    if (rows.Length || claudePadOpen || notice)
        strip := BuildClaudeStrip(rows, apps.Count > 1, oldest, notice)
    if (previous)
        previous.Destroy()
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

; shownPath is the request that the strip shows in full, so the row does not need to repeat it
DescribeSession(session, shownPath := "") {
    static colors := Map("approval", "FFD43B", "working", "89B4FA", "finished", "A6E3A1", "error", "F38BA8", "idle", "7F849C")
    static labels := Map("approval", "needs you", "working", "working", "finished", "finished", "error", "error", "idle", "idle")
    state := session["state"], requests := session["requests"]
    detail := state = "approval" ? session["detail"] : ""
    if (requests.Length && requests[1]["path"] = shownPath)
        detail := ""
    if (requests.Length > 1)
        detail := detail ? "(1 of " requests.Length ") " detail : "(+" requests.Length - 1 " more)"
    return {number: session["number"], status: labels[state], color: colors[state], project: session["name"],
        name: GetSessionName(session), app: session["app"], detail: detail}
}

; What the conversation is about. Claude Code keeps this in a file for each running session.
GetSessionName(session) {
    if (session["app"] = "opencode")
        return session["topic"] || "New session"
    try {
        text := FileRead(EnvGet("USERPROFILE") "\.claude\sessions\" session["claude"] ".json", "UTF-8")
        if (InStr(text, '"' session["id"] '"') && RegExMatch(text, '"name"\s*:\s*"((?:[^"\\]|\\.)+)"', &match))
            return RegExReplace(match[1], "\\(.)", "$1")
    }
    ; Otherwise use the tab title, without its changing symbol
    if (IsTerminalSession(session))
        return RegExReplace(GetSessionTab(session).title, "^[^\w]+") || "New session"
    return "New session"
}

BuildClaudeStrip(rows, showApp, request := 0, notice := 0) {
    ; E0x20 lets clicks pass through
    strip := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x20", "Claude sessions")
    strip.BackColor := "1E1E2E"
    strip.MarginX := 16, strip.MarginY := 12
    top := 12
    width := showApp ? 730 : 658  ; Of everything right of the dots
    if (notice) {
        strip.SetFont("s11 bold c" notice.color, "Segoe UI")
        strip.AddText("x16 y" top " 0x80", notice.text)
        top += 30
    }
    if (!rows.Length && claudePadOpen) {
        strip.SetFont("s10 norm cCDD6F4", "Segoe UI")
        strip.AddText("x16 y" top, "No sessions yet")
    }
    y := top
    for row in rows {
        ; SS_NOPREFIX (0x80), so & is shown, and SS_ENDELLIPSIS (0x4000) for text that does not fit
        strip.SetFont("s10 bold cFFFFFF", "Segoe UI")
        strip.AddText("x16 y" y " w20", row.number)
        strip.SetFont("s14 norm c" row.color, "Segoe UI")
        strip.AddText("x34 y" (y - 5) " w18", "●")
        strip.SetFont("s10 norm c" row.color, "Segoe UI")
        strip.AddText("x56 y" y " w80", row.status)
        strip.SetFont("s10 bold cFFFFFF", "Segoe UI")
        strip.AddText("x144 y" y " w240 h20 0x4080", row.project)
        strip.SetFont("s10 norm cCDD6F4", "Segoe UI")
        strip.AddText("x394 y" y " w320 h20 0x4080", row.name)
        strip.SetFont("s9 norm c7F849C", "Segoe UI")
        if (showApp)
            strip.AddText("x726 y" (y + 1) " w60", row.app)
        y += 24
        if (row.detail) {
            strip.SetFont("s9 norm c" row.color, "Segoe UI")
            strip.AddText("x144 y" (y - 2) " w" (width - 88) " h18 0x4080", row.detail)
            y += 20
        }
    }
    if (claudePadOpen && rows.Length) {
        y += 4
        keys := "1 to 9: go to session     Any other key: close"
        if (request) {
            strip.SetFont("s10 bold cFFD43B", "Segoe UI")
            strip.AddText("x56 y" (y + 4) " w" width " h20 0x4080", "Request from " request["from"])
            strip.SetFont("s10 norm cFFFFFF", "Consolas")
            box := strip.AddText("x56 y" (y + 28) " w" width " 0x80", request["full"])
            box.GetPos(, &boxTop, , &boxHeight)
            y := boxTop + boxHeight + 10
            always := request.Get("always", "")
            if (always) {
                strip.SetFont("s9 norm cCDD6F4", "Segoe UI")
                box := strip.AddText("x56 y" y " w" width " 0x80", "Shift and + would always allow " always)
                box.GetPos(, &boxTop, , &boxHeight)
                y := boxTop + boxHeight + 10
            }
            keys := "+: approve once     " (always ? "Shift and +: always allow     " : "") "-: deny     " keys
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
