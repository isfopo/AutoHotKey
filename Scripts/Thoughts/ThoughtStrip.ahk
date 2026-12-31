#Requires AutoHotkey v2.0

; Draws the held thoughts in the middle of the main monitor, clear of the session strip at the bottom.

; Shows the thoughts, "Where was I?" if that is open, or only the notice for a moment. Without any, it closes.
ShowThoughtStrip(thoughts, notice := "", color := "") {
    static strip := 0
    SetTimer(HideThoughtNotice, 0)
    previous := strip, strip := 0
    if (thoughts || shownPlaces || notice)
        strip := BuildThoughtStrip(thoughts, notice, color)
    if (previous)
        previous.Destroy()
    if (notice)
        SetTimer(HideThoughtNotice, -1500)
}

HideThoughtNotice() => ShowThoughtStrip(thoughtPadOpen && !shownPlaces ? ReadThoughts() : 0)

BuildThoughtStrip(thoughts, notice, color) {
    ; E0x20 lets clicks pass through
    strip := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x20", "Held thoughts")
    strip.BackColor := "1E1E2E"
    strip.MarginX := 16, strip.MarginY := 12
    y := 12
    ; SS_NOPREFIX (0x80), so & is shown, and SS_ENDELLIPSIS (0x4000) for text that does not fit
    if (notice) {
        strip.SetFont("s11 w600 c" color, "Atkinson Hyperlegible Next VF")
        strip.AddText("x16 y" y " 0x80", StrLen(notice) > 90 ? SubStr(notice, 1, 87) "..." : notice)
        y += 30
    }
    if (shownPlaces)
        AddPlaces(strip, y)
    else if (thoughts) {
        for thought in thoughts {
            chosen := A_Index = GetChosenNumber(thoughts)
            strip.SetFont("s9 w600 c89B4FA", "Atkinson Hyperlegible Next VF")
            if (chosen)
                strip.AddText("x16 y" y " w16", "▶")
            strip.SetFont("s10 w600 cFFFFFF", "Atkinson Hyperlegible Next VF")
            strip.AddText("x32 y" y " w20", A_Index)
            strip.SetFont("s9 norm c7F849C", "Atkinson Hyperlegible Next VF")
            strip.AddText("x56 y" (y + 1) " w40", DescribeAge(thought.time))
            strip.AddText("x100 y" (y + 1) " w220 h18 0x4080", thought.title)
            strip.AddText("x330 y" (y + 1) " w110 h18 0x4080", thought.app)
            strip.SetFont("s10 norm c" (chosen ? "FFFFFF" : "CDD6F4"), "Atkinson Hyperlegible Next VF")
            textBox := strip.AddText("x450 y" y " w400 0x80", thought.text)
            textBox.GetPos(, &boxTop, , &boxHeight)
            y := boxTop + boxHeight + 6
        }
        strip.SetFont("s9 norm c7F849C", "Atkinson Hyperlegible Next VF")
        if (thoughts.Length)
            strip.AddText("x32 y" (y + 4), "1 to 9: go back to it     Up, Down: choose     -: drop ▶     0: where was I?     Any other key: close")
        else
            strip.AddText("x16 y" y, "Nothing held. Press Ctrl and numpad * to hold a thought.     0: where was I?")
    }
    strip.Show("Hide AutoSize")
    WinGetPos(, , &width, &height, strip.Hwnd)
    MonitorGetWorkArea(MonitorGetPrimary(), &left, &top, &right, &bottom)
    ShowRaised(strip, "NoActivate x" (left + (right - left - width) // 2) " y" (top + (bottom - top - height) // 2))
    return strip
}

AddPlaces(strip, y) {
    strip.SetFont("s10 w600 c89B4FA", "Atkinson Hyperlegible Next VF")
    strip.AddText("x32 y" y, "Where was I?")
    y += 26
    for place in shownPlaces {
        strip.SetFont("s10 w600 cFFFFFF", "Atkinson Hyperlegible Next VF")
        strip.AddText("x32 y" y " w20", A_Index)
        strip.SetFont("s10 norm cCDD6F4", "Atkinson Hyperlegible Next VF")
        strip.AddText("x56 y" y " w450 h20 0x4080", place.title)
        strip.SetFont("s9 norm c7F849C", "Atkinson Hyperlegible Next VF")
        strip.AddText("x516 y" (y + 1) " w110 h18 0x4080", place.app)
        age := DescribeAge(place.left)
        strip.AddText("x636 y" (y + 1) " w80", age = "now" ? "just now" : age " ago")
        strip.AddText("x726 y" (y + 1) " w124", "spent " DescribeMinutes(Max(1, Round(place.spent / 60))))
        y += 24
    }
    strip.SetFont("s9 norm c7F849C", "Atkinson Hyperlegible Next VF")
    if (shownPlaces.Length)
        strip.AddText("x32 y" (y + 4), "1 to " shownPlaces.Length ": go back to it     0: held thoughts     Any other key: close")
    else
        strip.AddText("x32 y" y, "Nowhere else yet. Windows show up here after 30 seconds of use.     0: held thoughts")
}

DescribeAge(time) => DescribeMinutes(DateDiff(A_Now, time, "Minutes"))

DescribeMinutes(minutes) {
    return minutes < 1 ? "now" : minutes < 60 ? minutes "m" : minutes < 1440 ? minutes // 60 "h" : minutes // 1440 "d"
}
