#Requires AutoHotkey v2.0
#SingleInstance Force

; Hold Win and drag with the left button to move the window under the cursor.
; Hold Win and drag with the right button to resize it from the nearest corner.
#LButton::DragWindow("LButton", MoveWindowWithMouse)
#RButton::DragWindow("RButton", ResizeWindowWithMouse)

DragWindow(button, action) {
    ; Stop the Start menu from opening when Win is released
    Send("{Blind}{vkE8}")
    CoordMode("Mouse", "Screen")
    SetWinDelay(-1)

    ; Use real pixels, so monitors with different scaling behave (-4 = per-monitor v2)
    oldContext := DllCall("SetThreadDpiAwarenessContext", "Ptr", -4, "Ptr")
    try {
        MouseGetPos(&startX, &startY, &hwnd)
        if (hwnd && !IsShellWindow(hwnd) && WaitForDrag(button, startX, startY)) {
            WinActivate(hwnd)
            action(button, hwnd, startX, startY)
        }
    } catch Error {
        ; The window closed, or belongs to an app running as administrator
    } finally {
        if (oldContext)
            DllCall("SetThreadDpiAwarenessContext", "Ptr", oldContext, "Ptr")
    }
}

; Returns true once the mouse has moved a few pixels, or false if released first
WaitForDrag(button, startX, startY) {
    while GetKeyState(button, "P") {
        MouseGetPos(&x, &y)
        if (Abs(x - startX) > 5 || Abs(y - startY) > 5)
            return true
        Sleep(10)
    }
    return false
}

MoveWindowWithMouse(button, hwnd, startX, startY) {
    WinGetPos(&winX, &winY, &winW, &winH, hwnd)
    offsetX := startX - winX, offsetY := startY - winY

    ; Restore a maximized window, keeping the cursor at the same relative spot
    if (WinGetMinMax(hwnd) = 1) {
        ratioX := offsetX / winW, ratioY := offsetY / winH
        WinRestore(hwnd)
        WinGetPos(, , &winW, &winH, hwnd)
        offsetX := Round(winW * ratioX), offsetY := Round(winH * ratioY)
    }

    while GetKeyState(button, "P") {
        MouseGetPos(&x, &y)
        WinMove(x - offsetX, y - offsetY, , , hwnd)
        Sleep(10)
    }
}

ResizeWindowWithMouse(button, hwnd, startX, startY) {
    static WS_THICKFRAME := 0x40000, MinSize := 100

    if (WinGetMinMax(hwnd) = 1 || !(WinGetStyle(hwnd) & WS_THICKFRAME))
        return

    WinGetPos(&winX, &winY, &winW, &winH, hwnd)
    right := winX + winW, bottom := winY + winH
    fromLeft := startX < winX + winW / 2
    fromTop := startY < winY + winH / 2

    while GetKeyState(button, "P") {
        MouseGetPos(&x, &y)
        w := Max(MinSize, winW + (fromLeft ? startX - x : x - startX))
        h := Max(MinSize, winH + (fromTop ? startY - y : y - startY))
        newX := fromLeft ? right - w : winX
        newY := fromTop ? bottom - h : winY
        WinMove(newX, newY, w, h, hwnd)

        ; If the app enforces a larger minimum size, keep the opposite corner in place
        WinGetPos(, , &actualW, &actualH, hwnd)
        if (actualW != w || actualH != h)
            WinMove(fromLeft ? right - actualW : winX, fromTop ? bottom - actualH : winY, , , hwnd)
        Sleep(10)
    }
}

; The desktop, taskbars and Task View should never be moved
IsShellWindow(hwnd) {
    static ShellClasses := "Progman,WorkerW,Shell_TrayWnd,Shell_SecondaryTrayWnd,XamlExplorerHostIslandWindow"
    return InStr("," ShellClasses ",", "," WinGetClass(hwnd) ",")
}
