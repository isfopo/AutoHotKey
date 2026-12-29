# AutoHotKey scripts

Mouse and keyboard shortcuts for Windows 11: virtual desktop switching, window dragging, and a Caps Lock shortcut layer.

## Setup

1. Install [AutoHotkey v2](https://www.autohotkey.com/).
2. Clone this repository.
3. Double-click `Main.ahk`. It runs every script in one process, with one tray icon.

Hold `Caps Lock` + `/` to see all the shortcuts.

## Run at startup

Add a shortcut to `Main.ahk` to your Startup folder. Keep the scripts themselves in this folder, because `Main.ahk` loads them from `Scripts\`.

**By hand:** press `Win+R`, run `shell:startup`, then hold `Alt` and drag `Main.ahk` into the folder that opens. Holding `Alt` creates a shortcut instead of moving the file.

**With PowerShell**, from this folder:

```powershell
$startup = [Environment]::GetFolderPath('Startup')
$shortcut = (New-Object -ComObject WScript.Shell).CreateShortcut("$startup\AutoHotKey Main.lnk")
$shortcut.TargetPath = (Resolve-Path .\Main.ahk).Path
$shortcut.Save()
```

To stop it running at startup, delete the shortcut from the Startup folder.

### Windows running as administrator

Scripts started this way have no administrator rights, so the shortcuts do not work while an administrator window is focused. If you need them there, use a Task Scheduler task instead of the Startup shortcut:

1. Open Task Scheduler and choose **Create Task**.
2. On **General**, select **Run with highest privileges**.
3. On **Triggers**, add **At log on** for your user.
4. On **Actions**, start `AutoHotkey64.exe` from your AutoHotkey `v2` install folder, with the full path to `Main.ahk` in quotes as the argument.
5. On **Settings**, clear **Stop the task if it runs longer than**.

Apps opened with the Caps Lock shortcuts will then also run as administrator.

## Scripts

| File | What it does |
|---|---|
| `ReloadOnSave.ahk` | Reloads everything when a script is saved |
| `SwitchDesktops.ahk` | Middle button + Back/Forward switches desktops |
| `TiltDesktops.ahk` | Wheel tilt switches desktops; with the middle button held, it scrolls sideways |
| `DesktopOverview.ahk` | Middle button tap opens the desktop overview |
| `DragWindows.ahk` | `Win` + left-drag moves a window; `Win` + right-drag resizes it |
| `CapsLockShortcuts.ahk` | Caps Lock layer: apps, and moving between windows, tabs, and desktops, and arranging windows |
| `CheatSheet.ahk` | The list shown by `Caps Lock` + `/` |
| `OverrideVolumeControls.ahk` | Volume keys send arrow keys in editors and terminals |

## Making changes

- Saving any script reloads `Main.ahk` automatically.
- To add a script, put it in `Scripts\` and add an `#Include` line to `Main.ahk`, above `OverrideVolumeControls.ahk`.
- App paths are set in `CapsLockShortcuts.ahk`. Adjust them if your apps are installed elsewhere.
- When you change a shortcut, update `CheatSheet.ahk` too.

If a change does not take effect, right-click the tray icon and choose **Reload Script**.
