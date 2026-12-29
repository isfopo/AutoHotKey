#Requires AutoHotkey v2.0
#SingleInstance Force
#NoTrayIcon

; Run this at startup instead of Main.ahk. It gets the latest version of the scripts
; from GitHub, then starts Main.ahk. If the update fails, the current version starts.
problem := UpdateScripts(15000)
Run('"' A_AhkPath '" "' A_ScriptDir '\Main.ahk"', A_ScriptDir)

if (problem) {
    A_IconHidden := false
    TrayTip(problem, "Shortcuts not updated")
    Sleep(8000)  ; The notification can disappear when the script exits
}

; Returns an empty string, or the reason the scripts were not updated.
UpdateScripts(timeout) {
    ; Fail instead of asking for a sign-in
    EnvSet("GIT_TERMINAL_PROMPT", "0")
    EnvSet("GCM_INTERACTIVE", "never")

    try {
        ; The network may not be ready right after signing in, so keep trying until the timeout
        deadline := A_TickCount + timeout
        while (RunGit("fetch", deadline - A_TickCount) != 0) {
            if (deadline - A_TickCount < 3000)
                return "Could not reach GitHub. Using the current version."
            Sleep(2000)
        }
        ; Only moves forward to newer commits, so local commits and edits are never lost
        if (RunGit("merge --ff-only @{upstream}") != 0)
            return "Local changes are in the way. Run git pull to see them."
    } catch {
        return "Could not run Git. Using the current version."
    }
    return ""
}

; Runs a git command in this folder and returns its exit code. Stops it after timeout ms, if given.
RunGit(command, timeout := 0) {
    pid := 0
    stop := () => pid && Run('taskkill /F /T /PID ' pid, , "Hide")
    if (timeout)
        SetTimer(stop, -timeout)
    try
        return RunWait('git -C "' A_ScriptDir '" ' command, , "Hide", &pid)
    finally
        SetTimer(stop, 0)
}
