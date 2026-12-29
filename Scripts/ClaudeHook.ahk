#Requires AutoHotkey v2.0
#SingleInstance Off
#NoTrayIcon

; Claude Code runs this on its hook events (see the README). It saves what each session
; is doing to a small file, which ClaudePad.ahk reads. Main.ahk must not include it.
OnError((*) => ExitApp(0))  ; Never show an error in the middle of a Claude session
SaveSessionState(FileOpen("*", "r", "UTF-8").Read())
ExitApp(0)

SaveSessionState(input) {
    id := GetJsonText(input, "session_id")
    event := GetJsonText(input, "hook_event_name")
    if (!RegExMatch(id, "^[\w-]+$"))
        return

    folder := EnvGet("LOCALAPPDATA") "\ClaudePad"
    path := folder "\" id ".txt"
    if (event = "SessionEnd") {
        if (FileExist(path))
            FileDelete(path)
        return
    }

    old := Map("state", "", "started", A_NowUTC, "time", A_NowUTC, "agent", "", "tool", "", "viewed", "")
    if (FileExist(path))
        Loop Parse FileRead(path, "UTF-8"), "`n", "`r"
            if (split := InStr(A_LoopField, "="))
                old[SubStr(A_LoopField, 1, split - 1)] := SubStr(A_LoopField, split + 1)

    tool := GetJsonText(input, "tool_name")
    agent := GetJsonText(input, "agent_id")
    detail := ""
    switch event {
        case "SessionStart":
            if (GetJsonText(input, "source") = "compact")
                return
            state := "idle"
        case "UserPromptSubmit":
            state := "working"
        case "PermissionRequest":
            state := "approval"
            detail := DescribeRequest(input, tool)
        case "Notification":
            if (old["state"] = "approval")
                return
            state := "approval"
            detail := GetJsonText(input, "message")
        case "PostToolUse", "PostToolUseFailure":
            if (old["state"] = "approval") {
                ; Another tool or agent finishing does not mean the request was answered
                if (agent != old["agent"] || (tool != old["tool"] && !old["viewed"]))
                    return
            } else if (old["state"] = "working") {
                return
            } else if (old["state"] && (agent || DateDiff(A_NowUTC, old["time"], "Seconds") < 3)) {
                return  ; Left over from a turn that has just ended
            }
            state := "working"
        case "Stop":
            ; With agents still running, Claude carries on by itself later
            state := RegExMatch(input, '"type"\s*:\s*"(subagent|workflow)"') ? "working" : "finished"
        case "StopFailure":
            state := "error"
        case "Interrupt":
            state := "idle"
        default:
            return
    }

    if (!FindSessionProcesses(&claude, &host))
        return  ; No window to go to, such as a background session

    cwd := GetJsonText(input, "cwd")
    SplitPath(RTrim(cwd, "\/"), &name)
    text := "state=" state "`nname=" OneLine(name || cwd) "`ndetail=" OneLine(detail) "`ntool=" tool "`nagent=" agent
        . "`nclaude=" claude "`nhost=" host "`nstarted=" old["started"] "`ntime=" A_NowUTC "`nviewed="
    DirCreate(folder)
    ; Write it elsewhere first, so ClaudePad never reads half a file
    temp := path "." ProcessExist() ".tmp"
    FileAppend(text, temp, "UTF-8-RAW")
    FileMove(temp, path, true)
}

DescribeRequest(input, tool) {
    switch tool {
        case "AskUserQuestion": return "has a question for you"
        case "ExitPlanMode": return "has a plan to review"
    }
    for key in ["command", "file_path", "url"]
        if (value := GetJsonText(input, key))
            return "wants to " (key = "command" ? "run: " : "use " tool ": ") value
    return "wants to use " tool
}

; Finds the claude.exe that ran this hook, and the app whose window it is in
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

; Returns the first text value with this name. Quotes inside other values are escaped, so they cannot match.
GetJsonText(json, key) {
    if (!RegExMatch(json, '"' key '"\s*:\s*"((?:[^"\\]++|\\.)*+)"', &match))
        return ""
    text := StrReplace(match[1], "\\", Chr(1))
    text := StrReplace(StrReplace(StrReplace(text, "\n", "`n"), "\t", "`t"), "\r", "")
    text := StrReplace(StrReplace(text, '\"', '"'), "\/", "/")
    while (RegExMatch(text, "\\u([0-9a-fA-F]{4})", &code))
        text := StrReplace(text, code[0], Chr(Integer("0x" code[1])))
    return StrReplace(text, Chr(1), "\")
}

OneLine(text) {
    return SubStr(Trim(RegExReplace(text, "\s+", " ")), 1, 200)
}
