# AutoHotKey scripts

Mouse and keyboard shortcuts for Windows 11: virtual desktop switching, window dragging, and a Caps Lock shortcut layer.

## Setup

1. Install [AutoHotkey v2](https://www.autohotkey.com/).
2. Clone this repository.
3. Double-click `Main.ahk`. It runs every script in one process, with one tray icon.

Hold `Caps Lock` + `/` to see all the shortcuts.

## Run at startup

Add a shortcut to `Start.ahk` to your Startup folder. It pulls the latest version from GitHub, then starts `Main.ahk`. Keep the scripts themselves in this folder, because `Main.ahk` loads them from `Scripts\`.

If GitHub cannot be reached within about 15 seconds, or your local changes conflict with the update, the current version starts and a notification says why. Local commits and edits are never overwritten.

**By hand:** press `Win+R`, run `shell:startup`, then hold `Alt` and drag `Start.ahk` into the folder that opens. Holding `Alt` creates a shortcut instead of moving the file.

**With PowerShell**, from this folder:

```powershell
$startup = [Environment]::GetFolderPath('Startup')
$shortcut = (New-Object -ComObject WScript.Shell).CreateShortcut("$startup\AutoHotKey.lnk")
$shortcut.TargetPath = (Resolve-Path .\Start.ahk).Path
$shortcut.Save()
```

To stop it running at startup, delete the shortcut from the Startup folder.

### Windows running as administrator

Scripts started this way have no administrator rights, so the shortcuts do not work while an administrator window is focused. If you need them there, use a Task Scheduler task instead of the Startup shortcut:

1. Open Task Scheduler and choose **Create Task**.
2. On **General**, select **Run with highest privileges**.
3. On **Triggers**, add **At log on** for your user.
4. On **Actions**, start `AutoHotkey64.exe` from your AutoHotkey `v2` install folder, with the full path to `Start.ahk` in quotes as the argument.
5. On **Settings**, clear **Stop the task if it runs longer than**.

Apps opened with the Caps Lock shortcuts will then also run as administrator.

## Scripts

### `Scripts\`

| Script | What it does |
| --- | --- |
| `ReloadOnSave.ahk` | Reloads everything when a script is saved |
| `CheatSheet.ahk` | The list shown by `Caps Lock` + `/` |

### `Scripts\Navigation\`

| Script | What it does |
| --- | --- |
| `CapsLockShortcuts.ahk` | Caps Lock layer: apps, and moving between windows, tabs, and desktops, and arranging windows |
| `DesktopOverview.ahk` | Middle button tap opens the desktop overview |
| `SwitchDesktops.ahk` | Middle button + Back/Forward switches desktops |
| `TiltDesktops.ahk` | Wheel tilt switches desktops; with the middle button held, it scrolls sideways |
| `DragWindows.ahk` | `Win` + left-drag moves a window; `Win` + right-drag resizes it |

### `Scripts\Volume\`

| Script | What it does |
| --- | --- |
| `OverrideVolumeControls.ahk` | Volume keys send arrow keys in editors and terminals |

### `Scripts\AiSessions\`

| Script | What it does |
| --- | --- |
| `SessionPad.ahk` | Numpad keys that show the Claude Code and opencode sessions, go to one, and answer its requests |
| `SessionStrip.ahk` | Draws the strip |
| `Sessions.ahk` | Reads all sessions and works out which need you |
| `GoToSession.ahk` | Finds a session's window and Terminal tab |
| `Claude/ClaudeSessions.ahk` | Reads the Claude Code sessions |
| `Claude/ClaudeHook.ahk` | Run by Claude Code to save what each session is doing; not part of `Main.ahk` |
| `Opencode/OpencodeSessions.ahk` | Reads the opencode sessions |
| `Opencode/OpencodePad.js` | Run by opencode to do the same for its sessions |

### `Scripts\Thoughts\`

| Script | What it does |
| --- | --- |
| `ThoughtPad.ahk` | Numpad keys that hold short thoughts and go back to where they came from |
| `ThoughtStrip.ahk` | Draws the list |
| `Thoughts.ahk` | Saves the thoughts and finds their windows |
| `Places.ahk` | Notices which windows you spend time in, for "Where was I?" |

### `Scripts\Shared\`

| Script | What it does |
| --- | --- |
| `CloseOnAnyKey.ahk` | Closes an open numpad list on any key or click |
| `RaisedWindow.ahk` | Shows a window with rounded corners and a shadow |
| `TerminalTabs.ahk` | Finds and selects Windows Terminal tabs |

## Held thoughts

Press `Ctrl` + numpad `*`, type a line, and press `Enter` to hold a thought. You go straight back to the window you were in, and the thought remembers it.

Press numpad `*` to list them, oldest first, then `1` to `9` on the numpad to go back to the window one came from. `-` drops the thought marked `▶`: the one you last went back to, or the first. `Up` and `Down` choose another. Any other key or click closes the list.

There is room for nine. They are kept as plain text in `%LOCALAPPDATA%\HeldThoughts` until you drop them, also after a restart. In Windows Terminal, the tab is found by its title, so it is not selected if that has changed or another tab has the same one.

### Where was I?

With the list open, press `0` on the numpad to see the last five windows you spent at least 30 seconds in, most recent first, without the one you are in. Press a number to go back to one, or `0` again for your thoughts. Each Windows Terminal tab counts as its own place.

Time counts while a window is active and you used the mouse or keyboard in the last two minutes. Closed windows are left out, and windows are forgotten after 12 hours. Window titles stay in memory, and are only written to `%LOCALAPPDATA%\HeldThoughts` while the script is not running.

Numpad `*` no longer types its character; `Shift` + `8` still does.

## Claude Code and opencode sessions

A strip at the bottom center of the main monitor shows the sessions that need approval, have finished, or stopped with an error. Press numpad `/` to open it with every session, then `1` to `9` on the numpad to go to one. Any other key or click closes it and still reaches the active app, except `Esc`, which only closes it.

While it is open, it also shows the oldest permission request in full: `+` approves it once and `-` denies it, which stops the session like answering No. `Shift` + `+` also allows requests like it from now on; the strip shows the exact rule first, if there is one. The usual prompt stays in the session, and whichever is answered first counts. Questions with choices, plans, and requests over 15 lines or 1,000 characters have to be answered in the session.

Each row shows the status, project, and session name, and the app if both Claude Code and opencode have sessions open.

Colors: yellow needs your input, green has finished, blue is working, red stopped with an error, and gray is idle.

### Connect Claude Code

Add this entry to `hooks` in `~/.claude/settings.json` for each of these events: `SessionStart`, `UserPromptSubmit`, `PermissionRequest`, `PostToolUse`, `PostToolUseFailure`, `Stop`, `StopFailure`, `Interrupt`, and `SessionEnd`. For `Notification`, also add `"matcher": "permission_prompt|elicitation_dialog|elicitation_url_dialog"`. For `PermissionRequest`, leave out `"async"` and set `"timeout"` to `3600`, so the script can wait up to an hour for your answer. Use your own full paths:

```json
{
  "hooks": [
    {
      "type": "command",
      "command": "C:/path/to/AutoHotkey/v2/AutoHotkey64.exe",
      "args": ["/ErrorStdOut", "C:/path/to/AutoHotKey/Scripts/AiSessions/Claude/ClaudeHook.ahk"],
      "async": true,
      "timeout": 10
    }
  ]
}
```

### Connect opencode

This needs opencode 2. Create `~/.config/opencode/plugins/claude-pad/tui.js` with the full path of this repo, then restart any open opencode windows:

```js
export { default } from "file:///C:/path/to/AutoHotKey/Scripts/AiSessions/Opencode/OpencodePad.js"
```

opencode reopens old session tabs, so the strip leaves out idle ones that no window is showing.

### Support another AI tool

Add a folder for it next to `Claude` and `Opencode`, and call its functions from `Sessions.ahk`.

### Where states are kept

Session states are kept in `%LOCALAPPDATA%\ClaudePad`, including the command waiting for approval, and removed when the session ends.

## Making changes

- Saving any script reloads `Main.ahk` automatically.
- To add a script, put it in the folder it belongs to under `Scripts\` and add an `#Include` line to `Main.ahk`, above `OverrideVolumeControls.ahk`.
- App paths are set in `CapsLockShortcuts.ahk`. Adjust them if your apps are installed elsewhere.
- When you change a shortcut, update `CheatSheet.ahk` too.

If a change does not take effect, right-click the tray icon and choose **Reload Script**.
