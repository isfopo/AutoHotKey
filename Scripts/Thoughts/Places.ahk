#Requires AutoHotkey v2.0

; Notices which windows you spend real time in, so you can find your way back after an interruption.
; This stays in memory. It is only saved to a file while the script restarts.
recentPlaces := LoadPlaces()
SetTimer(NotePlace, 1000)
OnExit(SavePlaces)

GetPlacesPath() => EnvGet("LOCALAPPDATA") "\HeldThoughts\places.txt"

; Adds the last second to the window you are in, unless you have been away from the computer
NotePlace() {
    static visited := "", visitStart := 0, lastNote := A_TickCount
    elapsed := Min(A_TickCount - lastNote, 5000) / 1000
    lastNote := A_TickCount
    if (A_TimeIdle > 120000 || !(place := DescribeWorkWindow()))
        return
    key := GetPlaceKey(place)
    if (key != visited)
        visited := key, visitStart := A_TickCount
    if (!recentPlaces.Has(key))
        recentPlaces[key] := {spent: 0, left: A_Now}
    known := recentPlaces[key]
    known.window := place.window, known.pid := place.pid, known.app := place.app, known.title := place.title
    known.spent += elapsed
    if (A_TickCount - visitStart > 5000)  ; A quick look does not make it your last place
        known.left := A_Now
    ForgetOldPlaces()
}

; The active window, or 0 if it is part of Windows or of these scripts
DescribeWorkWindow() {
    static shell := "^(Progman|WorkerW|Shell_TrayWnd|Shell_SecondaryTrayWnd|XamlExplorerHostIslandWindow|Windows\.UI\.Core\.CoreWindow)$"
    place := DescribeActiveWindow()
    try
        if (place.window && place.pid != ProcessExist() && !RegExMatch(WinGetClass(place.window), shell))
            return place
    return 0
}

; Each Terminal tab is a place of its own. Other apps change their title too often for that.
GetPlaceKey(place) => place.window "|" (place.app = "WindowsTerminal" ? place.title : "")

; The last few places you spent at least 30 seconds in, most recent first, without the one you are in
GetRecentPlaces() {
    static LIMIT := 5
    here := DescribeActiveWindow()
    places := []
    for key, place in recentPlaces {
        if (place.spent < 30 || key == GetPlaceKey(here) || !IsPlaceOpen(place))
            continue
        index := 1
        while (index <= places.Length && StrCompare(places[index].left, place.left) >= 0)
            index++
        places.InsertAt(index, place)
    }
    if (places.Length > LIMIT)
        places.RemoveAt(LIMIT + 1, places.Length - LIMIT)
    return places
}

IsPlaceOpen(place) {
    DetectHiddenWindows(true)  ; Include windows on other virtual desktops
    try
        return WinExist(place.window) && WinGetPID(place.window) = place.pid
    return false
}

ForgetOldPlaces() {
    old := []
    for key, place in recentPlaces
        if (DateDiff(A_Now, place.left, "Hours") >= 12)
            old.Push(key)
    for key in old
        recentPlaces.Delete(key)
}

SavePlaces(*) {
    lines := ""
    for key, place in recentPlaces
        if (place.spent >= 30)
            lines .= place.window "`t" place.pid "`t" Round(place.spent) "`t" place.left "`t" place.app "`t" place.title "`n"
    try {
        SplitPath(GetPlacesPath(), , &folder)
        DirCreate(folder)
        newFile := FileOpen(GetPlacesPath(), "w", "UTF-8-RAW")
        newFile.Write(lines)
        newFile.Close()
    }
}

LoadPlaces() {
    places := Map()
    try {
        Loop Parse FileRead(GetPlacesPath(), "UTF-8"), "`n", "`r" {
            field := StrSplit(A_LoopField, "`t")
            if (field.Length != 6)
                continue
            place := {window: Integer(field[1]), pid: Integer(field[2]), spent: Integer(field[3]),
                left: field[4], app: field[5], title: field[6]}
            places[GetPlaceKey(place)] := place
        }
        FileDelete(GetPlacesPath())
    }
    return places
}
