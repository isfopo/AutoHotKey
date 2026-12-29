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
*s::FocusOrRun("ahk_exe Ssms.exe", "C:\Program Files\Microsoft SQL Server Management Studio 22\Release\Common7\IDE\SSMS.exe")
*v::FocusOrRun("ahk_exe devenv.exe", "C:\Program Files\Microsoft Visual Studio\18\Professional\Common7\IDE\devenv.exe")
*c::FocusOrRun("ahk_exe zed.exe", EnvGet("LOCALAPPDATA") "\Programs\Zed\Zed.exe")
*b::FocusOrRun("ahk_exe brave.exe", EnvGet("LOCALAPPDATA") "\BraveSoftware\Brave-Browser\Application\brave.exe")
*e::FocusOrRun("ahk_class CabinetWClass", "explorer.exe")

; Virtual desktops: previous, next
*u::Send("^#{Left}")
*o::Send("^#{Right}")

; Tabs in the current app: next, previous
*j::StepTab(true)
*k::StepTab(false)

; Window switcher (Alt+Tab): previous, next. Release Caps Lock to choose.
*h::StepSwitcher("+{Tab}")
*l::StepSwitcher("{Tab}")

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
    ;if (WinActive("ahk_exe devenv.exe") || WinActive("ahk_exe Ssms.exe"))
    ;    Send(forward ? "^!{PgDn}" : "^!{PgUp}")
    ;else if (WinActive("ahk_exe zed.exe"))
    ;    Send(forward ? "^{PgDn}" : "^{PgUp}")
    ;else
        Send(forward ? "^{Tab}" : "^+{Tab}")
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
