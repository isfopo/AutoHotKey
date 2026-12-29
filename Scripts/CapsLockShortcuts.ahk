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
*u::Send("^#{Left}")
*o::Send("^#{Right}")

; Tabs in the current app: previous, next
*j::StepTab(false)
*k::StepTab(true)

; Window switcher (Alt+Tab): previous, next. Release Caps Lock to choose.
*h::StepSwitcher("+{Tab}")
*l::StepSwitcher("{Tab}")

; Current window or tab. These act once per press, however long the key is held.
*Space::PressOnce(ThisHotkey, () => Send("!{Tab}"))
*g::PressOnce(ThisHotkey, NextAppWindow)
*x::PressOnce(ThisHotkey, CloseTab)
*w::PressOnce(ThisHotkey, ToggleMaximize)
*s::PressOnce(ThisHotkey, MinimizeWindow)
*a::PressOnce(ThisHotkey, () => Send("#{Left}"))
*d::PressOnce(ThisHotkey, () => Send("#{Right}"))
*q::PressOnce(ThisHotkey, () => Send("#+{Left}"))
*e::PressOnce(ThisHotkey, () => Send("#+{Right}"))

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
    JumpToDesktop(Integer(SubStr(ThisHotkey, 2)))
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

; The style checks skip the desktop, the taskbar, and dialogs that cannot be resized
ToggleMaximize() {
    static WS_MAXIMIZEBOX := 0x10000
    hwnd := WinGetID("A")
    if (WinGetStyle(hwnd) & WS_MAXIMIZEBOX)
        WinGetMinMax(hwnd) = 1 ? WinRestore(hwnd) : WinMaximize(hwnd)
}

MinimizeWindow() {
    static WS_MINIMIZEBOX := 0x20000
    hwnd := WinGetID("A")
    if (WinGetStyle(hwnd) & WS_MINIMIZEBOX)
        WinMinimize(hwnd)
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
