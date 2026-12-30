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
