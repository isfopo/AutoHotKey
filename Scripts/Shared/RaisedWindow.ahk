#Requires AutoHotkey v2.0

; Shows a window with rounded corners, no outline, and a shadow that is stronger than the one Windows draws.
ShowRaised(window, options) {
    ; DWMWA_WINDOW_CORNER_PREFERENCE: round, and DWMWA_BORDER_COLOR: none
    DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", window.Hwnd, "UInt", 33, "Int*", 2, "UInt", 4)
    DllCall("dwmapi\DwmSetWindowAttribute", "Ptr", window.Hwnd, "UInt", 34, "UInt*", 0xFFFFFFFE, "UInt", 4)
    window.Show(options)
    AddShadow(window)
}

; The shadow is a click-through window of its own, with a hole where the window is.
; The window owns it, so they close together.
AddShadow(window) {
    static WS_EX_LAYERED := 0x80000, WS_EX_TRANSPARENT := 0x20, ULW_ALPHA := 2
    static started := StartGdiPlus()
    scale := A_ScreenDPI / 96
    spread := Round(36 * scale), drop := Round(10 * scale), radius := 8 * scale
    WinGetPos(&x, &y, &width, &height, window.Hwnd)
    fullWidth := width + 2 * spread, fullHeight := height + 2 * spread + drop

    info := Buffer(40, 0)  ; BITMAPINFOHEADER: 32 bits per pixel, top row first
    NumPut("UInt", 40, "Int", fullWidth, "Int", -fullHeight, "UShort", 1, "UShort", 32, info)
    dc := DllCall("CreateCompatibleDC", "Ptr", 0, "Ptr")
    bitmap := DllCall("CreateDIBSection", "Ptr", dc, "Ptr", info, "UInt", 0, "Ptr*", 0, "Ptr", 0, "UInt", 0, "Ptr")
    previous := DllCall("SelectObject", "Ptr", dc, "Ptr", bitmap, "Ptr")
    DllCall("gdiplus\GdipCreateFromHDC", "Ptr", dc, "Ptr*", &canvas := 0)
    DllCall("gdiplus\GdipSetSmoothingMode", "Ptr", canvas, "Int", 4)  ; Antialias

    hole := CreateRoundedPath(spread + 1, spread + 1, width - 2, height - 2, radius)
    DllCall("gdiplus\GdipSetClipPath", "Ptr", canvas, "Ptr", hole, "Int", 4)  ; Exclude
    DllCall("gdiplus\GdipDeletePath", "Ptr", hole)
    ; Layers that get smaller and darker add up to a soft edge
    layers := 18
    Loop layers {
        grow := spread * (1 - A_Index / layers)
        path := CreateRoundedPath(spread - grow, spread + drop - grow, width + 2 * grow, height + 2 * grow, radius + grow)
        DllCall("gdiplus\GdipCreateSolidFill", "UInt", Round(1 + 14 * A_Index / layers) << 24, "Ptr*", &brush := 0)
        DllCall("gdiplus\GdipFillPath", "Ptr", canvas, "Ptr", brush, "Ptr", path)
        DllCall("gdiplus\GdipDeleteBrush", "Ptr", brush)
        DllCall("gdiplus\GdipDeletePath", "Ptr", path)
    }

    shadow := Gui("-Caption +ToolWindow +AlwaysOnTop -DPIScale +E" (WS_EX_LAYERED | WS_EX_TRANSPARENT) " +Owner" window.Hwnd, "Shadow")
    place := Buffer(8), size := Buffer(8), origin := Buffer(8, 0)
    NumPut("Int", x - spread, "Int", y - spread, place), NumPut("Int", fullWidth, "Int", fullHeight, size)
    DllCall("UpdateLayeredWindow", "Ptr", shadow.Hwnd, "Ptr", 0, "Ptr", place, "Ptr", size, "Ptr", dc, "Ptr", origin,
        "UInt", 0, "UInt*", 0x01FF0000, "UInt", ULW_ALPHA)  ; Use the bitmap's own transparency
    DllCall("ShowWindow", "Ptr", shadow.Hwnd, "Int", 8)  ; SW_SHOWNA, so it does not take the focus
    window.shadow := shadow  ; Keeps it open, because AutoHotkey destroys a window that nothing refers to

    DllCall("gdiplus\GdipDeleteGraphics", "Ptr", canvas)
    DllCall("SelectObject", "Ptr", dc, "Ptr", previous)
    DllCall("DeleteObject", "Ptr", bitmap)
    DllCall("DeleteDC", "Ptr", dc)
}

StartGdiPlus() {
    DllCall("LoadLibrary", "Str", "gdiplus")
    input := Buffer(24, 0), NumPut("UInt", 1, input)
    DllCall("gdiplus\GdiplusStartup", "Ptr*", &token := 0, "Ptr", input, "Ptr", 0)
    return token
}

CreateRoundedPath(x, y, width, height, radius) {
    size := radius * 2, right := x + width - size, bottom := y + height - size
    DllCall("gdiplus\GdipCreatePath", "Int", 0, "Ptr*", &path := 0)
    for corner in [[x, y, 180], [right, y, 270], [right, bottom, 0], [x, bottom, 90]]
        DllCall("gdiplus\GdipAddPathArc", "Ptr", path, "Float", corner[1], "Float", corner[2],
            "Float", size, "Float", size, "Float", corner[3], "Float", 90)
    DllCall("gdiplus\GdipClosePathFigure", "Ptr", path)
    return path
}
