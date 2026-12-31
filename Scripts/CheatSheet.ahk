#Requires AutoHotkey v2.0
#SingleInstance Force
#Include Shared\RaisedWindow.ahk

; Hold Caps Lock + / to show every shortcut. Update the lists below when they change.
#HotIf GetKeyState("CapsLock", "P")

; SC035 is the / key ("*/" would be read as the end of a comment)
*SC035::
{
    sheet := BuildCheatSheet()
    ShowRaised(sheet, "NoActivate Center")
    while (GetKeyState("SC035", "P") && GetKeyState("CapsLock", "P"))
        Sleep(20)
    sheet.Destroy()
}

#HotIf

BuildCheatSheet() {
    left := [
        ["CAPS LOCK: APPS"],
        ["T", "Windows Terminal"],
        ["R", "SSMS"],
        ["V", "Visual Studio"],
        ["C", "Zed"],
        ["B", "Brave"],
        ["F", "File Explorer"],
        ["Same key again", "App's next window"],
        ["CAPS LOCK: NAVIGATION"],
        ["H  L", "Switcher: previous, next"],
        ["J  K", "Previous, next tab"],
        ["U  O", "Previous, next desktop"],
        ["I", "Desktop overview"],
        ["I, then H  J  K  L", "Pick window, then Enter"],
        ["N  M", "Back, forward"],
        ["1 to 9", "Go to that desktop"],
        ["Space", "Last window"],
        ["G", "App's next window"],
        ["CAPS LOCK: CURRENT WINDOW"],
        ["W  A  S  D", "Snap, like Win + arrows"],
        ["Q  E", "Monitor to the left, right"],
        ["X", "Close tab"],
        ["CAPS LOCK: OTHER"],
        ["/", "This list"]
    ]
    right := [
        ["MIDDLE BUTTON"],
        ["Tap", "Desktop overview"],
        ["Hold + Back/Forward", "Switch desktop"],
        ["Hold + tilt wheel", "Scroll sideways"],
        ["WHEEL"],
        ["Tilt", "Switch desktop"],
        ["WINDOWS KEY"],
        ["Win + left-drag", "Move window"],
        ["Win + right-drag", "Resize window"],
        ["VOLUME KEYS IN EDITORS"],
        ["Up / Down", "Arrow up / down"],
        ["+ Shift / Ctrl / Alt", "Same, with that key"],
        ["+ Mute", "Alt + arrow"],
        ["CLAUDE, OPENCODE: NUMPAD"],
        ["/", "Open, close session list"],
        ["/, then 1 to 9", "Go to that session"],
        ["/, then +  -", "Approve, deny request"],
        ["/, then Shift and +", "Always allow"],
        ["HELD THOUGHTS: NUMPAD"],
        ["Ctrl and *", "Hold a thought"],
        ["*", "Open, close the list"],
        ["*, then 1 to 9", "Go back to its window"],
        ["*, then Up  Down", "Choose a thought"],
        ["*, then -", "Drop the chosen thought"],
        ["*, then 0", "Where was I? Last windows"]
    ]

    ; E0x20 lets clicks pass through
    sheet := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x20", "Shortcuts")
    sheet.BackColor := "1E1E2E"
    sheet.MarginX := 24, sheet.MarginY := 20
    AddCheatSheetColumn(sheet, left, 24)
    AddCheatSheetColumn(sheet, right, 384)
    return sheet
}

AddCheatSheetColumn(sheet, rows, x) {
    y := 20
    for row in rows {
        if (row.Length = 1) {
            y += A_Index = 1 ? 0 : 12
            sheet.SetFont("s9 w600 c89B4FA", "Atkinson Hyperlegible Next VF")
            sheet.AddText("x" x " y" y " w330", row[1])
        } else {
            sheet.SetFont("s10 w600 cFFFFFF", "Atkinson Hyperlegible Next VF")
            sheet.AddText("x" x " y" y " w150", row[1])
            sheet.SetFont("s10 norm cCDD6F4", "Atkinson Hyperlegible Next VF")
            sheet.AddText("x" (x + 155) " y" y " w175", row[2])
        }
        y += 24
    }
}
