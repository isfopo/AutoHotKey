#Requires AutoHotkey v2.0
#SingleInstance Off
#NoTrayIcon

; Claude Code runs this on its hook events (see the README). It saves what each session
; is doing to small files, which SessionPad.ahk reads. Main.ahk must not include it.
; For a permission request it waits, so SessionPad can answer. Claude shows its usual
; prompt at the same time, and uses whichever answer comes first.
OnError((*) => ExitApp(0))  ; Never show an error in the middle of a Claude session
HandleHookEvent(FileOpen("*", "r", "UTF-8").Read())
ExitApp(0)

HandleHookEvent(input) {
    id := GetJsonText(input, "session_id")
    if (!RegExMatch(id, "^[\w-]+$"))
        return
    folder := EnvGet("LOCALAPPDATA") "\ClaudePad\"
    path := folder id ".txt"
    old := ReadFields(path)
    agent := GetJsonText(input, "agent_id")
    detail := ""

    switch GetJsonText(input, "hook_event_name") {
        case "SessionStart":
            if (GetJsonText(input, "source") = "compact")
                return
            state := "idle"
        case "SessionEnd":
            RemoveRequests(folder id)
            if (FileExist(path))
                FileDelete(path)
            return
        case "UserPromptSubmit":
            state := "working"
        case "PermissionRequest":
            WaitForAnswer(input, folder, id, agent, old)
            return
        case "Notification":
            if (FileExist(folder id ".*.request"))
                return  ; Already shown
            state := "approval"
            detail := GetJsonText(input, "message")
        case "PostToolUse", "PostToolUseFailure":
            RemoveRequests(folder id, (request) => request["key"] = GetRequestKey(input, agent))
            if (old["state"] = "working")
                return
            ; Ignore what is left over from a turn that has just ended
            if (old["state"] && (agent || DateDiff(A_NowUTC, old["time"], "Seconds") < 3))
                return
            state := "working"
        case "Stop":
            RemoveRequests(folder id, (request) => request["agent"] = "")
            ; With agents still running, Claude carries on by itself later
            state := RegExMatch(input, '"type"\s*:\s*"(subagent|workflow)"') ? "working" : "finished"
        case "StopFailure":
            RemoveRequests(folder id, (request) => request["agent"] = "")
            state := "error"
        case "Interrupt":  ; Also sent after answering No at the prompt
            RemoveRequests(folder id)
            state := "idle"
        default:
            return
    }

    if (FindSessionProcesses(&claude, &host))
        SaveSession(path, input, state, detail, claude, host, old["started"])
}

SaveSession(path, input, state, detail, claude, host, started) {
    cwd := EnvGet("CLAUDE_PROJECT_DIR") || GetJsonText(input, "cwd")  ; The current folder can change
    SplitPath(RTrim(StrReplace(cwd, "/", "\"), "\"), &name)
    WriteFields(path, Map("state", state, "name", OneLine(name || cwd), "detail", OneLine(detail),
        "claude", claude, "host", host, "started", started || A_NowUTC, "time", A_NowUTC))
}

; --- Permission requests ---

; Saves the request, then waits for SessionPad to rename its file to .allow, .always or .deny.
; Stops when the file is gone, because the request was answered at the prompt.
WaitForAnswer(input, folder, id, agent, old) {
    ; Nobody is watching an unattended run, so do not hold it up
    if (InStr(EnvGet("CLAUDE_CODE_ENTRYPOINT"), "sdk") = 1 || !FindSessionProcesses(&claude, &host))
        return
    if (!old["state"])
        SaveSession(folder id ".txt", input, "working", "", claude, host, "")

    tool := GetJsonText(input, "tool_name")
    DescribeRequest(input, tool, &detail, &full, &answerable)
    rules := GetAlwaysRules(input, &always)
    base := folder id "." ProcessExist()
    WriteFields(base ".request", Map("detail", OneLine(detail), "full", full, "always", always, "agent", agent,
        "key", GetRequestKey(input, agent), "hook", ProcessExist(), "claude", claude, "time", A_NowUTC))
    if (!answerable)
        return

    while (FileExist(base ".request")) {
        Sleep(100)
        if (Mod(A_Index, 20) = 0 && !ProcessExist(claude)) {
            RemoveRequests(base)
            return
        }
    }
    ; Like answering No at the prompt, denying also stops Claude so you can say what to do instead
    static decisions := Map("allow", '"behavior":"allow"', "always", '"behavior":"allow","updatedPermissions":[{1}]',
        "deny", '"behavior":"deny","message":"The user denied this request.","interrupt":true')
    for answer, decision in decisions {
        if (FileExist(base "." answer)) {
            FileDelete(base "." answer)
            FileAppend('{"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{'
                . StrReplace(decision, "{1}", rules) '}}}', "*", "UTF-8-RAW")
            return
        }
    }
}

; Claude suggests rules that allow requests like this one from now on. Returns them as JSON,
; and describes them in always. Both are empty if there are none, or too many to show.
GetAlwaysRules(input, &always) {
    static maxLength := 300
    static places := Map("session", "in this session", "localSettings", "in this project",
        "projectSettings", "in this project, for everyone", "userSettings", "in every project")
    rules := "", always := ""
    if (toolInput := GetToolInput(input))
        input := StrReplace(input, toolInput, "{}")  ; Its contents could look like a suggestion
    for update in GetJsonObjects(input, "permission_suggestions") {
        place := GetJsonText(update, "destination")
        if (GetJsonText(update, "type") != "addRules" || GetJsonText(update, "behavior") != "allow" || !places.Has(place))
            continue
        names := ""
        for rule in GetJsonObjects(update, "rules") {
            tool := GetJsonText(rule, "toolName"), content := GetJsonText(rule, "ruleContent")
            names .= (names ? ", " : "") (content = "" ? "any use of " tool : tool "(" content ")")
        }
        if (!names)
            continue
        always .= (always ? "; " : "") names " " places[place]
        rules .= (rules ? "," : "") update
    }
    if (StrLen(always) > maxLength)
        rules := always := ""
    return rules
}

; full is what the user approves, so answerable is false if it does not show everything
DescribeRequest(input, tool, &detail, &full, &answerable) {
    static maxLength := 1000, maxLines := 15
    toolInput := GetToolInput(input)
    answerable := true
    switch tool {
        case "AskUserQuestion", "ExitPlanMode":
            detail := tool = "ExitPlanMode" ? "has a plan to review" : "has a question for you"
            full := "", answerable := false
            return
        case "Bash", "PowerShell", "Monitor":
            full := GetJsonText(toolInput, "command")
            detail := "wants to run: " full
        case "Edit", "Write", "NotebookEdit":
            full := GetJsonText(toolInput, "file_path") || GetJsonText(toolInput, "notebook_path")
            detail := "wants to change: " full
            full := tool " " full "`n(Go to the session to see the change itself)"
        default:
            full := tool " " toolInput
            detail := "wants to use " full
    }
    StrReplace(full, "`n", , , &lines)
    if (Trim(full) = "" || StrLen(full) > maxLength || lines >= maxLines)
        answerable := false
}

; Identifies a tool call, to tell which request it was when it finishes
GetRequestKey(input, agent) {
    toolInput := GetToolInput(input)
    return agent " " GetJsonText(input, "tool_name") " " StrLen(toolInput) " "
        . DllCall("ntdll\RtlComputeCrc32", "UInt", 0, "Str", toolInput, "UInt", StrLen(toolInput) * 2, "UInt")
}

RemoveRequests(base, matches := (*) => true) {
    Loop Files base "*.request" {
        try {
            if (matches(ReadFields(A_LoopFileFullPath)))
                FileDelete(A_LoopFileFullPath)
        }
    }
}

; --- Files of name=value lines ---

ReadFields(path) {
    fields := Map(), fields.Default := ""
    try
        Loop Parse FileRead(path, "UTF-8"), "`n"
            if (split := InStr(A_LoopField, "="))
                fields[SubStr(A_LoopField, 1, split - 1)] := StrReplace(SubStr(A_LoopField, split + 1), Chr(1), "`n")
    return fields
}

WriteFields(path, fields) {
    text := ""
    for name, value in fields
        text .= name "=" StrReplace(StrReplace(value, "`r"), "`n", Chr(1)) "`n"
    SplitPath(path, , &folder)
    DirCreate(folder)
    ; Write it elsewhere first, so SessionPad never reads half a file
    temp := path "." ProcessExist() ".tmp"
    FileAppend(text, temp, "UTF-8-RAW")
    FileMove(temp, path, true)
}

; --- Processes ---

; Finds the claude.exe that ran this hook, and the app whose window it is in.
; Returns false if there is no window to go to, such as for a background session.
FindSessionProcesses(&claude, &host) {
    static WS_VISIBLE := 0x10000000
    claude := 0, host := 0
    DetectHiddenWindows(true)  ; Include windows on other virtual desktops
    try {
        pid := ProcessGetParent()
        Loop 12 {
            if (!claude && ProcessGetName(pid) = "claude.exe")
                claude := pid
            if (claude)
                for hwnd in WinGetList("ahk_pid " pid)
                    if (WinGetStyle(hwnd) & WS_VISIBLE && WinGetTitle(hwnd) != "") {
                        host := pid
                        return true
                    }
            pid := ProcessGetParent(pid)
        }
    }
    return false
}

; --- JSON ---

; Returns the first text value with this name. Quotes inside other values are escaped, so they cannot match.
GetJsonText(json, key) {
    if (!RegExMatch(json, '"' key '"\s*:\s*"', &match))
        return ""
    start := match.Pos + match.Len
    return UnescapeJson(SubStr(json, start, FindJsonEnd(json, start, true) - start))
}

; Returns the objects in the first list with this name, each as JSON
GetJsonObjects(json, key) {
    objects := []
    if (!RegExMatch(json, '"' key '"\s*:\s*\[', &match))
        return objects
    position := match.Pos + match.Len
    while (RegExMatch(json, "\G[\s,]*\{", &match, position)) {
        start := match.Pos + match.Len, end := FindJsonEnd(json, start, false)
        objects.Push("{" SubStr(json, start, end - start) "}")
        position := end + 1
    }
    return objects
}

; Returns the tool's input as JSON
GetToolInput(json) {
    if (!RegExMatch(json, '"tool_input"\s*:\s*\{', &match))
        return ""
    start := match.Pos + match.Len
    return "{" SubStr(json, start, FindJsonEnd(json, start, false) - start) "}"
}

; Finds the quote that ends a text value, or the bracket that ends an object
FindJsonEnd(json, start, inText) {
    static QUOTE := 34, BACKSLASH := 92, OPEN := 123, CLOSE := 125
    textOnly := inText, depth := 1, position := start, length := StrLen(json), pointer := StrPtr(json)
    while (position <= length) {
        char := NumGet(pointer, (position - 1) * 2, "UShort")
        if (inText && char = BACKSLASH)
            position++
        else if (char = QUOTE) {
            if (textOnly)
                return position
            inText := !inText
        } else if (!inText && char = OPEN)
            depth++
        else if (!inText && char = CLOSE && --depth = 0)
            return position
        position++
    }
    return length + 1
}

UnescapeJson(text) {
    static escapes := Map("n", "`n", "t", "`t", "r", "`r", "b", "", "f", "")
    result := "", start := 1
    while (slash := InStr(text, "\", , start)) {
        result .= SubStr(text, start, slash - start)
        char := SubStr(text, slash + 1, 1)
        if (char == "u") {
            result .= Chr(Integer("0x" SubStr(text, slash + 2, 4)))
            start := slash + 6
        } else {
            result .= escapes.Has(char) ? escapes[char] : char
            start := slash + 2
        }
    }
    return result SubStr(text, start)
}

OneLine(text) {
    return SubStr(Trim(RegExReplace(SubStr(text, 1, 2000), "\s+", " ")), 1, 200)
}
