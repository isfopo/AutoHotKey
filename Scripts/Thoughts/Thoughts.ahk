#Requires AutoHotkey v2.0

; Keeps the held thoughts in a file, so they survive a reload or restart, and finds the windows they came from.
; Each line is one thought, oldest first: id, time, window, process, app, title, text

GetThoughtsPath() => EnvGet("LOCALAPPDATA") "\HeldThoughts\thoughts.txt"

ReadThoughts() {
    thoughts := []
    if (!FileExist(GetThoughtsPath()))
        return thoughts
    Loop Parse FileRead(GetThoughtsPath(), "UTF-8"), "`n", "`r" {
        field := StrSplit(A_LoopField, "`t")
        if (field.Length = 7)
            thoughts.Push({id: field[1], time: field[2], window: Integer(field[3]), pid: Integer(field[4]),
                app: field[5], title: field[6], text: field[7]})
    }
    return thoughts
}

SaveThoughts(thoughts) {
    lines := ""
    for thought in thoughts
        lines .= thought.id "`t" thought.time "`t" thought.window "`t" thought.pid "`t"
            . thought.app "`t" thought.title "`t" thought.text "`n"
    path := GetThoughtsPath()
    SplitPath(path, , &folder)
    DirCreate(folder)
    ; Replace the file in one step, so a crash cannot leave half of it
    newFile := FileOpen(path ".new", "w", "UTF-8-RAW")
    newFile.Write(lines)
    newFile.Close()
    FileMove(path ".new", path, true)
}

HoldThought(text, place) {
    thoughts := ReadThoughts()
    thoughts.Push({id: A_Now "-" A_TickCount "-" thoughts.Length, time: A_Now, window: place.window, pid: place.pid,
        app: place.app, title: place.title, text: OneLine(text)})
    SaveThoughts(thoughts)
}

DescribeActiveWindow() {
    place := {window: 0, pid: 0, app: "", title: ""}
    try {
        window := WinExist("A")
        title := OneLine(WinGetTitle(window))
        if (title = "")  ; The desktop or taskbar
            return place
        place := {window: window, pid: WinGetPID(window), app: RegExReplace(WinGetProcessName(window), "i)\.exe$"),
            title: CleanTabTitle(title)}
    }
    return place
}

; The window the thought came from, or after a restart of its app, one with the same title. 0 if there is none.
FindThoughtWindow(thought) {
    if (!thought.window)
        return 0
    DetectHiddenWindows(true)  ; Include windows on other virtual desktops
    try
        if (WinExist(thought.window) && WinGetPID(thought.window) = thought.pid)
            return thought.window
    for window in WinGetList("ahk_exe " thought.app ".exe")
        try
            if (WinGetStyle(window) & 0x10000000 && CleanTabTitle(OneLine(WinGetTitle(window))) == thought.title)  ; WS_VISIBLE
                return window
    return 0
}

GoToThoughtWindow(window, thought) {
    DetectHiddenWindows(true)
    try {
        WinActivate(window)
        if (thought.app = "WindowsTerminal" && CleanTabTitle(OneLine(WinGetTitle(window))) !== thought.title)
            SelectOnlyTab(window, thought.title, true)
    }
}

OneLine(text) => Trim(RegExReplace(text, "\s+", " "))
