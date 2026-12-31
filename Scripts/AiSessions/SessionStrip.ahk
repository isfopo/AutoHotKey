#Requires AutoHotkey v2.0

; Shows the sessions in the strip. SessionPad.ahk decides whether it is open.

UpdateSessionStrip() {
    global sessionPadRequest
    static strip := 0, shown := ""
    sessions := GetSessions()
    apps := Map()
    for session in sessions
        apps[session["app"]] := true
    waiting := GetWaitingSessions(sessions)
    if (!sessionPadOpen)
        sessions := waiting

    ; Only an open strip shows a request in full, so only then can it be answered
    oldest := sessionPadOpen ? GetOldestRequest(sessions) : 0
    path := oldest ? oldest["path"] : ""
    if (path != sessionPadRequest.path)
        sessionPadRequest := {path: path, since: A_TickCount, text: oldest ? oldest["full"] : "", always: oldest ? oldest.Get("always", "") : ""}

    notice := A_TickCount < sessionPadNotice.until ? sessionPadNotice : 0
    rows := []
    contents := sessionPadOpen path "|" (notice ? notice.text : "") "|" apps.Count "`n"
    for session in sessions {
        row := DescribeSession(session, path)
        rows.Push(row)
        contents .= row.number "|" row.status "|" row.project "|" row.name "|" row.app "|" row.detail "`n"
    }
    if (contents = shown)
        return
    shown := contents

    previous := strip, strip := 0
    if (rows.Length || sessionPadOpen || notice)
        strip := BuildSessionStrip(rows, apps.Count > 1, oldest, notice)
    if (previous)
        previous.Destroy()
}

; shownPath is the request that the strip shows in full, so the row does not need to repeat it
DescribeSession(session, shownPath := "") {
    static colors := Map("approval", "FFD43B", "working", "89B4FA", "finished", "A6E3A1", "error", "F38BA8", "idle", "7F849C")
    static labels := Map("approval", "needs you", "working", "working", "finished", "finished", "error", "error", "idle", "idle")
    state := session["state"], requests := session["requests"]
    detail := state = "approval" ? session["detail"] : ""
    if (requests.Length && requests[1]["path"] = shownPath)
        detail := ""
    if (requests.Length > 1)
        detail := detail ? "(1 of " requests.Length ") " detail : "(+" requests.Length - 1 " more)"
    return {number: session["number"], status: labels[state], color: colors[state], project: session["name"],
        name: GetSessionName(session), app: session["app"], detail: detail}
}

BuildSessionStrip(rows, showApp, request := 0, notice := 0) {
    ; E0x20 lets clicks pass through
    strip := Gui("+AlwaysOnTop -Caption +ToolWindow +E0x20", "AI sessions")
    strip.BackColor := "1E1E2E"
    strip.MarginX := 16, strip.MarginY := 12
    top := 12
    width := showApp ? 730 : 658  ; Of everything right of the dots
    if (notice) {
        strip.SetFont("s11 w600 c" notice.color, "Atkinson Hyperlegible Next VF")
        strip.AddText("x16 y" top " 0x80", notice.text)
        top += 30
    }
    if (!rows.Length && sessionPadOpen) {
        strip.SetFont("s10 norm cCDD6F4", "Atkinson Hyperlegible Next VF")
        strip.AddText("x16 y" top, "No sessions yet")
    }
    y := top
    for row in rows {
        ; SS_NOPREFIX (0x80), so & is shown, and SS_ENDELLIPSIS (0x4000) for text that does not fit
        strip.SetFont("s10 w600 cFFFFFF", "Atkinson Hyperlegible Next VF")
        strip.AddText("x16 y" y " w20", row.number)
        strip.SetFont("s14 norm c" row.color, "Atkinson Hyperlegible Next VF")
        strip.AddText("x34 y" (y - 5) " w18", "●")
        strip.SetFont("s10 norm c" row.color, "Atkinson Hyperlegible Next VF")
        strip.AddText("x56 y" y " w80", row.status)
        strip.SetFont("s10 w600 cFFFFFF", "Atkinson Hyperlegible Next VF")
        strip.AddText("x144 y" y " w240 h20 0x4080", row.project)
        strip.SetFont("s10 norm cCDD6F4", "Atkinson Hyperlegible Next VF")
        strip.AddText("x394 y" y " w320 h20 0x4080", row.name)
        strip.SetFont("s9 norm c7F849C", "Atkinson Hyperlegible Next VF")
        if (showApp)
            strip.AddText("x726 y" (y + 1) " w60", row.app)
        y += 24
        if (row.detail) {
            strip.SetFont("s9 norm c" row.color, "Atkinson Hyperlegible Next VF")
            strip.AddText("x144 y" (y - 2) " w" (width - 88) " h18 0x4080", row.detail)
            y += 20
        }
    }
    if (sessionPadOpen && rows.Length) {
        y += 4
        keys := "1 to 9: go to session     Any other key: close"
        if (request) {
            strip.SetFont("s10 w600 cFFD43B", "Atkinson Hyperlegible Next VF")
            strip.AddText("x56 y" (y + 4) " w" width " h20 0x4080", "Request from " request["from"])
            strip.SetFont("s10 norm cFFFFFF", "Atkinson Hyperlegible Mono VF")
            box := strip.AddText("x56 y" (y + 28) " w" width " 0x80", request["full"])
            box.GetPos(, &boxTop, , &boxHeight)
            y := boxTop + boxHeight + 10
            always := request.Get("always", "")
            if (always) {
                strip.SetFont("s9 norm cCDD6F4", "Atkinson Hyperlegible Next VF")
                box := strip.AddText("x56 y" y " w" width " 0x80", "Shift and + would always allow " always)
                box.GetPos(, &boxTop, , &boxHeight)
                y := boxTop + boxHeight + 10
            }
            keys := "+: approve once     " (always ? "Shift and +: always allow     " : "") "-: deny     " keys
        }
        strip.SetFont("s9 norm c7F849C", "Atkinson Hyperlegible Next VF")
        strip.AddText("x56 y" y, keys)
    }
    strip.Show("Hide AutoSize")
    WinGetPos(, , &width, &height, strip.Hwnd)
    MonitorGetWorkArea(MonitorGetPrimary(), &left, , &right, &bottom)
    ShowRaised(strip, "NoActivate x" (left + (right - left - width) // 2) " y" (bottom - height - 16))
    return strip
}
