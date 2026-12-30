#Requires AutoHotkey v2.0
#SingleInstance Force

; Caps Lock does nothing on its own. Hold it for the shortcuts below.
; When changing them, update CheatSheet.ahk too.
SetCapsLockState("AlwaysOff")

; Holding a shortcut repeats quickly, so allow more before AutoHotkey warns
A_MaxHotkeysPerInterval := 200

; Alt must not stay down if the script reloads while the window switcher is open
switcherOpen := false
OnExit(CloseSwitcher)

; The monitor last used in the desktop overview, and a count that cancels older focus moves
overviewMonitor := 0, overviewRequest := 0

*CapsLock::return
*CapsLock Up::CloseSwitcher()

#HotIf GetKeyState("CapsLock", "P")

; Apps: start it, switch to it, or move to its next window
*t::FocusOrRun("ahk_exe WindowsTerminal.exe", "wt.exe")
*r::FocusOrRun("ahk_exe Ssms.exe", "C:\Program Files\Microsoft SQL Server Management Studio 22\Release\Common7\IDE\SSMS.exe")
*v::FocusOrRun("ahk_exe devenv.exe", "C:\Program Files\Microsoft Visual Studio\18\Professional\Common7\IDE\devenv.exe")
*c::FocusOrRun("ahk_exe zed.exe", EnvGet("LOCALAPPDATA") "\Programs\Zed\Zed.exe")
*b::FocusOrRun("ahk_exe brave.exe", EnvGet("LOCALAPPDATA") "\BraveSoftware\Brave-Browser\Application\brave.exe")
*f::FocusOrRun("ahk_class CabinetWClass", "explorer.exe")

; Virtual desktops: previous, next
*u::KeepOverview(() => Send("^#{Left}"))
*o::KeepOverview(() => Send("^#{Right}"))

; Desktop overview, the same as tapping the middle button
*i::PressOnce(ThisHotkey, () => Send("#{Tab}"))

; Tabs in the current app: previous, next. In the desktop overview: down, up.
*j::IsOverviewOpen() ? StepOverview("{Down}") : StepTab(false)
*k::IsOverviewOpen() ? StepOverview("{Up}") : StepTab(true)

; Window switcher (Alt+Tab): previous, next. Release Caps Lock to choose.
; In the desktop overview: left, right, on to the next monitor. Press Enter to choose.
*h::IsOverviewOpen() ? StepOverview("{Left}") : StepSwitcher("+{Tab}")
*l::IsOverviewOpen() ? StepOverview("{Right}") : StepSwitcher("{Tab}")

; Current window or tab. These act once per press, however long the key is held.
*Space::PressOnce(ThisHotkey, () => Send("!{Tab}"))
*g::PressOnce(ThisHotkey, NextAppWindow)
*x::PressOnce(ThisHotkey, CloseTab)
*q::PressOnce(ThisHotkey, () => Send("#+{Left}"))
*e::PressOnce(ThisHotkey, () => Send("#+{Right}"))

; Snapping, the same as Win + arrow keys. Press again to carry on to the next monitor.
*w::PressOnce(ThisHotkey, () => SnapWindow("#{Up}"))
*a::PressOnce(ThisHotkey, () => SnapWindow("#{Left}"))
*s::PressOnce(ThisHotkey, () => SnapWindow("#{Down}"))
*d::PressOnce(ThisHotkey, () => SnapWindow("#{Right}"))

; Back and forward, in browsers, File Explorer and other apps that support these keys
*n::PressOnce(ThisHotkey, () => Send("{Browser_Back}"))
*m::PressOnce(ThisHotkey, () => Send("{Browser_Forward}"))

*1::
*2::
*3::
*4::
*5::
*6::
*7::
*8::
*9::
{
    target := Integer(SubStr(ThisHotkey, 2))
    KeepOverview(() => JumpToDesktop(target))
}

#HotIf

; --- Apps ---

FocusOrRun(winTitle, path) {
    windows := GetAppWindows(winTitle, false)

    ; Already in the app: the last window in the list was used longest ago
    if (windows.Length && WinActive(winTitle)) {
        if (windows.Length > 1)
            WinActivate(windows[-1])
        return
    }

    ; Prefer this desktop, then any other virtual desktop
    if (!windows.Length)
        windows := GetAppWindows(winTitle, true)

    if (windows.Length)
        WinActivate(windows[1])
    else
        Run('"' path '"')
}

; --- Tabs ---

; Ctrl+Tab follows tab order in most apps. In the ones below it goes by most recently
; used instead, so use their own next and previous tab shortcuts.
StepTab(forward) {
    if (WinActive("ahk_exe devenv.exe") || WinActive("ahk_exe Ssms.exe"))
        Send(forward ? "^!{PgDn}" : "^!{PgUp}")
    else if (WinActive("ahk_exe zed.exe"))
        Send(forward ? "^{PgDn}" : "^{PgUp}")
    else
        Send(forward ? "^{Tab}" : "^+{Tab}")
}

; Closes the current tab. Terminal and Zed's terminal pass Ctrl+W to the shell, and
; Visual Studio does not always assign it, so those apps need other keys.
CloseTab() {
    if (WinActive("ahk_exe WindowsTerminal.exe"))
        Send("^+w")
    else if (WinActive("ahk_exe devenv.exe") || WinActive("ahk_exe Ssms.exe") || WinActive("ahk_exe zed.exe"))
        Send("^{F4}")
    else
        Send("^w")
}

; --- Current window ---

; Runs the action, then waits for the key to be released so key repeat is ignored
PressOnce(hotkeyName, action) {
    try action()
    KeyWait(SubStr(hotkeyName, 2))
}

; Moves to the current program's next window on this desktop, wrapping around at the end
NextAppWindow() {
    current := WinExist("A")
    if (!current)
        return

    ; A Map sorts its keys, so the order stays the same whichever window was used last
    sorted := Map()
    for hwnd in GetAppWindows("ahk_exe " WinGetProcessName(current), false)
        sorted[hwnd] := true

    first := 0, next := 0
    for hwnd in sorted {
        first := first || hwnd
        if (!next && hwnd > current)
            next := hwnd
    }
    target := next || first
    if (target && target != current)
        WinActivate(target)
}

; Windows suggests other windows after a snap, and those take the focus. Go back to the
; snapped window first, so the next press moves it on instead of doing nothing.
SnapWindow(keys) {
    static snapped := 0
    if (snapped && WinActive("ahk_class XamlExplorerHostIslandWindow") && WinExist(snapped)) {
        WinActivate(snapped)
        WinWaitActive(snapped, , 0.3)
    }
    snapped := WinExist("A")
    Send(keys)
}

; --- Window switcher ---

; Opens the Alt+Tab switcher, or moves through it if it is already open.
; Alt stays down until Caps Lock is released, which keeps the switcher on screen.
StepSwitcher(keys) {
    global switcherOpen
    if (!switcherOpen) {
        switcherOpen := true
        Send("{Blind}{Alt down}")
    }
    Send("{Blind}" keys)

    ; Caps Lock was released while this ran, so its release was handled too early
    if (!GetKeyState("CapsLock", "P"))
        CloseSwitcher()
}

; The Alt+Tab switcher and the suggestions after a snap use the same window class, so rule
; those out. The title is the one used when Windows is in English.
IsOverviewOpen() {
    return !switcherOpen && WinActive("ahk_class XamlExplorerHostIslandWindow")
        && WinGetTitle("A") != "Snap Assist"
}

; Switches desktops from the overview, then goes back to the windows on the same monitor
KeepOverview(switchDesktop) {
    static Overview := "ahk_class XamlExplorerHostIslandWindow"
    global overviewMonitor

    if (!IsOverviewOpen()) {
        switchDesktop()
        return
    }

    CancelOverviewFocus()
    focus := GetOverviewFocus()
    if (focus.part = "windows")
        overviewMonitor := focus.monitor

    before := GetDesktops().current
    switchDesktop()
    deadline := A_TickCount + 300
    while (GetDesktops().current = before && A_TickCount < deadline)
        Sleep(10)

    ; It usually stays open, and Win+Tab would then close it, so check first
    if (WinWaitNotActive(Overview, , 0.1)) {
        Send("#{Tab}")
        WinWaitActive(Overview, , 1)
    }

    ; Give the new desktop's windows a moment to appear. Another switch restarts this.
    SetTimer(FocusLastMonitor, -150)
}

; Moves the selection in the overview, or goes back to the windows if they lost the focus.
; Left and Right carry on to the next monitor, since arrow keys stay within one.
StepOverview(key) {
    CancelOverviewFocus()
    focus := GetOverviewFocus()
    step := key = "{Right}" ? 1 : key = "{Left}" ? -1 : 0

    if (focus.part = "desktops")
        FocusLastMonitor()
    else if (focus.part = "windows" && step && IsLastInOverview(focus, step)) {
        if (FocusOverviewWindows(GetNextMonitor(focus.monitor, step)))
            Send(step > 0 ? "{Home}" : "{End}")
    } else
        Send(key)
}

CancelOverviewFocus() {
    global overviewRequest
    overviewRequest += 1
    SetTimer(FocusLastMonitor, 0)
}

FocusLastMonitor() => FocusOverviewWindows(overviewMonitor)

; Switching desktops leaves the focus on the row of desktops, maybe on another monitor.
; Tab goes through the controls on every monitor, so press it until the focus is on a
; window on the wanted monitor. If that one has none, use another, or the starting one last.
; Returns true if a window has the focus.
FocusOverviewWindows(monitor) {
    global overviewRequest
    request := overviewRequest += 1
    focus := GetOverviewFocus(), firstFound := 0
    start := focus.part = "windows" ? focus.monitor : 0

    ; Each monitor has about three stops, and it can take up to two rounds
    Loop MonitorGetCount() * 6 + 3 {
        if (request != overviewRequest || !IsOverviewOpen())
            return false
        if (focus.part = "windows") {
            if (!monitor || focus.monitor = monitor || focus.monitor = firstFound)
                return true
            if (focus.monitor != start)
                firstFound := firstFound || focus.monitor
            else if (A_Index > 1 && !firstFound)
                return true
        }

        Send("{Tab}")
        previous := focus, deadline := A_TickCount + 150
        Loop {
            Sleep(10)
            focus := GetOverviewFocus()
        } until (focus.id != previous.id || focus.part != previous.part
            || focus.monitor != previous.monitor || A_TickCount > deadline)
    }
    return false
}

; Returns true if there are no more windows after the focused one, or before it if step is -1
IsLastInOverview(focus, step) {
    static ListItem := 50007
    try {
        ; IUIAutomationTreeWalker::GetNextSiblingElement or GetPreviousSiblingElement
        ComCall(14, GetUIAutomation(), "Ptr*", &ptr := 0)
        walker := ComValue(13, ptr)
        ComCall(step > 0 ? 6 : 7, walker, "Ptr", focus.element, "Ptr*", &ptr := 0)
        if (!ptr)
            return true
        sibling := ComValue(13, ptr)
        ComCall(21, sibling, "Int*", &controlType := 0)  ; IUIAutomationElement::get_CurrentControlType
        return controlType != ListItem
    }
    return false
}

; Returns the monitor to the right, or to the left if step is -1, wrapping around
GetNextMonitor(current, step) {
    static MONITOR_DEFAULTTONEAREST := 2

    ; A Map sorts its keys, so this lists them from left to right, then top to bottom
    sorted := Map()
    Loop MonitorGetCount() {
        MonitorGet(A_Index, &left, &top, &right, &bottom)
        rect := Buffer(16)
        NumPut("Int", left, "Int", top, "Int", right, "Int", bottom, rect)
        sorted[left * 100000 + top] := DllCall("MonitorFromRect", "Ptr", rect, "UInt", MONITOR_DEFAULTTONEAREST, "Ptr")
    }

    monitors := [], position := 1
    for , monitor in sorted {
        monitors.Push(monitor)
        if (monitor = current)
            position := A_Index
    }
    return monitors[Mod(position - 1 + step + monitors.Length, monitors.Length) + 1]
}

; Returns the focused control with its id and monitor, and its part of the overview:
; "windows", "desktops", or "" if neither. Windows 11 uses these control names internally.
GetOverviewFocus() {
    static MONITOR_DEFAULTTONEAREST := 2
    focus := { part: "", id: "", monitor: 0, element: 0 }
    try {
        ; IUIAutomation::GetFocusedElement and get_ControlViewWalker
        ComCall(8, GetUIAutomation(), "Ptr*", &ptr := 0)
        element := focus.element := ComValue(13, ptr)
        ComCall(14, GetUIAutomation(), "Ptr*", &ptr := 0)
        walker := ComValue(13, ptr)

        ; Use real pixels, so monitors with different scaling behave (-4 = per-monitor v2)
        rect := Buffer(16, 0)
        oldContext := DllCall("SetThreadDpiAwarenessContext", "Ptr", -4, "Ptr")
        try {
            ComCall(43, element, "Ptr", rect)  ; IUIAutomationElement::get_CurrentBoundingRectangle
            focus.monitor := DllCall("MonitorFromRect", "Ptr", rect, "UInt", MONITOR_DEFAULTTONEAREST, "Ptr")
        } finally {
            if (oldContext)
                DllCall("SetThreadDpiAwarenessContext", "Ptr", oldContext, "Ptr")
        }

        ; Look at the focused control, then at the ones that contain it
        Loop 4 {
            ComCall(29, element, "Ptr*", &ptr := 0)  ; IUIAutomationElement::get_CurrentAutomationId
            id := ptr ? StrGet(ptr, "UTF-16") : ""
            DllCall("oleaut32\SysFreeString", "Ptr", ptr)
            if (A_Index = 1)
                focus.id := id
            if (id = "SwitchItemListControl")
                focus.part := "windows"
            else if (id = "DesktopsListScrollViewer")
                focus.part := "desktops"
            if (focus.part)
                break

            ComCall(3, walker, "Ptr", element, "Ptr*", &ptr := 0)  ; GetParentElement
            if (!ptr)
                break
            element := ComValue(13, ptr)
        }
    }
    return focus
}

GetUIAutomation() {
    static uia := ComObject("{ff48dba4-60ef-4201-aa87-54103eef594e}", "{30cbe57d-d9d0-452a-ab13-7ac5ac4825ee}")
    return uia
}

; Letting go of Alt switches to the selected window
CloseSwitcher(*) {
    global switcherOpen
    if (switcherOpen) {
        switcherOpen := false
        Send("{Blind}{Alt up}")
    }
}

; Lists an app's windows, most recently used first, on this desktop or on the others
GetAppWindows(winTitle, otherDesktops) {
    static WS_VISIBLE := 0x10000000, WS_EX_TOOLWINDOW := 0x80, DWMWA_CLOAKED := 14, CLOAKED_BY_SHELL := 2

    ; Windows on other virtual desktops count as hidden, and are cloaked by the shell
    DetectHiddenWindows(true)
    windows := []
    for hwnd in WinGetList(winTitle) {
        try {
            if (!(WinGetStyle(hwnd) & WS_VISIBLE) || WinGetExStyle(hwnd) & WS_EX_TOOLWINDOW || WinGetTitle(hwnd) = "")
                continue
            cloaked := 0
            DllCall("dwmapi\DwmGetWindowAttribute", "Ptr", hwnd, "UInt", DWMWA_CLOAKED, "UInt*", &cloaked, "UInt", 4)
            if (cloaked = (otherDesktops ? CLOAKED_BY_SHELL : 0))
                windows.Push(hwnd)
        }
    }
    DetectHiddenWindows(false)
    return windows
}

; --- Virtual desktops ---

; Windows can only step left or right, so work out how many steps are needed
JumpToDesktop(target) {
    desktops := GetDesktops()
    if (!desktops.current || target > desktops.count)
        return

    key := target > desktops.current ? "{Right}" : "{Left}"
    Loop Abs(target - desktops.current) {
        before := GetDesktops().current
        Send("^#" key)

        ; Wait for each switch to register, so quick steps are not dropped
        deadline := A_TickCount + 300
        while (GetDesktops().current = before && A_TickCount < deadline)
            Sleep(10)
    }
}

GetDesktops() {
    static RegKey := "HKCU\Software\Microsoft\Windows\CurrentVersion\Explorer\VirtualDesktops", IdLength := 32

    ids := RegRead(RegKey, "VirtualDesktopIDs", "")
    currentId := RegRead(RegKey, "CurrentVirtualDesktop", "")
    count := StrLen(ids) // IdLength, current := 0
    Loop count {
        if (SubStr(ids, (A_Index - 1) * IdLength + 1, IdLength) = currentId)
            current := A_Index
    }
    return { count: count, current: current }
}
