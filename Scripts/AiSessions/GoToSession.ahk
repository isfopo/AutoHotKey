#Requires AutoHotkey v2.0

; Finds the window and the Terminal tab that a session is in, and goes there.

GoToSession(session) {
    if (!session["active"])
        ShowOpencodeSession(session)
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

; Finds the app whose window this program is in
GetHost(pid) {
    static WS_VISIBLE := 0x10000000
    static hosts := Map()
    if (hosts.Has(pid) && ProcessExist(hosts[pid]))
        return hosts[pid]
    DetectHiddenWindows(true)  ; Include windows on other virtual desktops
    try {
        if (window := GetSessionTab(Map("pid", pid)).window)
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

IsTerminalSession(session) {
    try
        return ProcessGetName(session["host"]) = "WindowsTerminal.exe"
    return false
}

; Joins the session's console for a moment to read its tab's title and window, or to set the title
GetSessionTab(session, newTitle := "") {
    static GW_OWNER := 4
    static ignoreCtrlC := DllCall("SetConsoleCtrlHandler", "Ptr", 0, "Int", true)
    tab := {title: "", window: 0}
    if (!DllCall("AttachConsole", "UInt", session["pid"]))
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
    marker := "AI session " session["pid"]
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
