#Requires AutoHotkey v2.0
#SingleInstance Force

; Holds up to nine short thoughts, each with the window you were in, so you do not have to remember them.
; Ctrl and numpad * takes a new one. Numpad * lists them: press 1 to 9 to go back to where
; one came from, Up and Down to choose one, - to drop it, or any other key or click to close the list.
; 0 switches between that list and "Where was I?", the last few windows you spent real time in.
thoughtPadOpen := false
chosenThought := ""  ; Id of the thought that - drops: the last one you went back to, unless you choose another
shownPlaces := 0  ; The windows in "Where was I?", or 0 while it is not shown

#Include ..\Shared\CloseOnAnyKey.ahk
#Include ..\Shared\RaisedWindow.ahk
#Include ..\Shared\TerminalTabs.ahk
#Include Thoughts.ahk
#Include Places.ahk
#Include ThoughtStrip.ahk

NumpadMult::
{
    SetThoughtPadOpen(!thoughtPadOpen)
    KeyWait("NumpadMult")  ; Ignore key repeat
}

^NumpadMult::
{
    AskForThought()
    KeyWait("NumpadMult")
}

; Numpad 1 to 9 by position, so they work with Num Lock on or off
#HotIf thoughtPadOpen
SC04F::GoToThoughtNumber(1)
SC050::GoToThoughtNumber(2)
SC051::GoToThoughtNumber(3)
SC04B::GoToThoughtNumber(4)
SC04C::GoToThoughtNumber(5)
SC04D::GoToThoughtNumber(6)
SC047::GoToThoughtNumber(7)
SC048::GoToThoughtNumber(8)
SC049::GoToThoughtNumber(9)
SC052::  ; Numpad 0
{
    SwitchThoughtList()
    KeyWait("SC052")  ; Ignore key repeat
}
#HotIf thoughtPadOpen && !shownPlaces
Up::ChooseThought(-1)
Down::ChooseThought(1)
NumpadSub::
{
    DropChosenThought()
    KeyWait("NumpadSub")  ; Ignore key repeat, so one press never drops two
}
#HotIf

SetThoughtPadOpen(open, notice := "", color := "") {
    global thoughtPadOpen, shownPlaces := 0
    if (open && !thoughtPadOpen)
        WatchForClose(() => SetThoughtPadOpen(false))
    else if (!open && thoughtPadOpen)
        StopWatchingForClose()
    thoughtPadOpen := open
    ShowThoughtStrip(open ? ReadThoughts() : 0, notice, color)
}

; Switches between the held thoughts and "Where was I?"
SwitchThoughtList() {
    global shownPlaces
    if (shownPlaces) {
        SetThoughtPadOpen(true)
        return
    }
    shownPlaces := GetRecentPlaces()
    ShowThoughtStrip(0)
}

GoToPlaceNumber(number) {
    places := shownPlaces
    if (number <= places.Length && !IsPlaceOpen(places[number])) {
        ShowThoughtStrip(0, "The window for " number " is closed", "FFD43B")
        return
    }
    SetThoughtPadOpen(false)
    if (number <= places.Length)
        GoToThoughtWindow(places[number].window, places[number])
}

GoToThoughtNumber(number) {
    global chosenThought
    if (shownPlaces) {
        GoToPlaceNumber(number)
        return
    }
    thoughts := ReadThoughts()
    if (number > thoughts.Length) {
        SetThoughtPadOpen(false)
        return
    }
    chosenThought := thoughts[number].id
    if (window := FindThoughtWindow(thoughts[number])) {
        SetThoughtPadOpen(false)
        GoToThoughtWindow(window, thoughts[number])
    } else
        SetThoughtPadOpen(true, "The window for " number " is closed", "FFD43B")
}

ChooseThought(step) {
    global chosenThought
    thoughts := ReadThoughts()
    if (!thoughts.Length)
        return
    chosenThought := thoughts[Mod(GetChosenNumber(thoughts) - 1 + step + thoughts.Length, thoughts.Length) + 1].id
    SetThoughtPadOpen(true)
}

DropChosenThought() {
    global chosenThought
    thoughts := ReadThoughts()
    if (!thoughts.Length)
        return
    dropped := thoughts.RemoveAt(GetChosenNumber(thoughts))
    SaveThoughts(thoughts)
    chosenThought := ""
    SetThoughtPadOpen(thoughts.Length > 0, "✕  Dropped: " dropped.text, "F38BA8")
}

; The chosen thought's place in the list, or the first if none is chosen
GetChosenNumber(thoughts) {
    for thought in thoughts
        if (thought.id = chosenThought)
            return A_Index
    return 1
}

; Asks for a thought, then goes back to the window you were in
AskForThought() {
    static box := 0
    if (box) {
        WinActivate(box.Hwnd)
        return
    }
    if (ReadThoughts().Length >= 9) {
        SetThoughtPadOpen(true, "Nine is the limit. Drop one to hold another.", "FFD43B")
        return
    }
    SetThoughtPadOpen(false)
    place := DescribeActiveWindow()
    box := Gui("+AlwaysOnTop -Caption +ToolWindow", "Hold a thought")
    box.BackColor := "1E1E2E"
    box.MarginX := 24, box.MarginY := 20
    box.SetFont("s10 w600 c89B4FA", "Atkinson Hyperlegible Next VF")
    box.AddText("x24 y20 w560 h20 0x4080", "Hold a thought" (place.window ? " from " place.title : ""))
    ; The input has no padding of its own, so it sits inside a larger field of the same color
    box.SetFont("s12 norm cFFFFFF", "Atkinson Hyperlegible Next VF")
    input := box.AddEdit("x40 y67 w528 Limit200 -E0x200 Background313244")
    input.GetPos(, , , &inputHeight)
    field := box.AddText("x24 y52 w560 h" (inputHeight + 24) " 0x4000000 Background313244")  ; WS_CLIPSIBLINGS, to stay behind it
    RoundCorners(field, 10)
    box.SetFont("s9 norm c7F849C", "Atkinson Hyperlegible Next VF")
    box.AddText("x24 y" (52 + inputHeight + 24 + 12) " w560", "Enter: hold it     Esc: cancel")
    box.AddButton("Hidden Default w1 h1 xp yp", "Hold").OnEvent("Click", (*) => Finish(input.Value))
    box.OnEvent("Escape", (*) => Finish(""))
    box.OnEvent("Close", (*) => Finish(""))
    MonitorGetWorkArea(MonitorGetPrimary(), &left, &top, &right, &bottom)
    box.Show("Hide AutoSize")
    WinGetPos(, , &width, &height, box.Hwnd)
    ShowRaised(box, "x" (left + (right - left - width) // 2) " y" (top + (bottom - top - height) // 2))
    WinActivate(box.Hwnd)
    input.Focus()

    Finish(text) {
        text := OneLine(text)
        if (text != "")
            HoldThought(text, place)  ; Before closing the box, so an error cannot lose what you typed
        wasActive := WinActive(box.Hwnd)
        box.Destroy()
        box := 0
        if (wasActive && place.window && WinExist(place.window))
            WinActivate(place.window)
        if (text != "")
            SetThoughtPadOpen(false, "✓  Held: " text, "A6E3A1")
    }
}

RoundCorners(control, radius) {
    WinGetPos(, , &width, &height, control.Hwnd)
    size := radius * 2 * A_ScreenDPI // 96
    region := DllCall("CreateRoundRectRgn", "Int", 0, "Int", 0, "Int", width + 1, "Int", height + 1, "Int", size, "Int", size, "Ptr")
    DllCall("SetWindowRgn", "Ptr", control.Hwnd, "Ptr", region, "Int", true)  ; Windows owns the region from here on
}
