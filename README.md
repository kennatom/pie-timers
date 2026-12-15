# Pie Timers

A visual countdown timer for meetings, with alarms for repeating tasks, built for people who lose track of time. A pie-shaped dial, like a Time Timer, shrinks as your next meeting gets closer. Bars underneath show every other timer at a glance. When a meeting is due, a chime plays and a Windows pop-up appears over whatever you're working on.

Pie Timers runs entirely on your PC. There's nothing to install, no admin rights needed, and no internet connection. It works on locked-down work PCs, including ones where PowerShell runs in Constrained Language mode.

![The Pie Timers window counting down to a meeting, next to its task list](docs/screenshot.png)

**[Download the latest release](https://github.com/kennatom/pie-timers/releases/latest)** (`PieTimers.zip`), then follow the [installation steps](#installation).

## Contents

- [Features](#features)
- [Requirements](#requirements)
- [Installation](#installation)
  - [Option A: the default folder (recommended)](#option-a-the-default-folder-recommended)
  - [Option B: a folder of your choice](#option-b-a-folder-of-your-choice)
  - [Start it automatically when you sign in](#start-it-automatically-when-you-sign-in)
- [Using Pie Timers](#using-pie-timers)
- [Repeating tasks](#repeating-tasks)
- [Your meeting list (meetings.csv)](#your-meeting-list-meetingscsv)
- [Options](#options)
- [Troubleshooting](#troubleshooting)
- [How it works](#how-it-works)
- [Uninstalling](#uninstalling)
- [Files in this package](#files-in-this-package)

## Features

- **Pie dial** shows the time left in the current hour, changing color as the meeting gets closer: grey (over an hour), teal (under an hour), amber (under 15 minutes), red (under 5 minutes).
- **Bars for every timer** shrink in real time on a shared scale. Click a bar to show that timer on the dial.
- **Chime** when a timer reaches zero, repeated every minute for 5 minutes until you tap the dial to clear it.
- **Windows pop-up** for each meeting that stays on screen until you click OK, even when the timer window is hidden behind other windows.
- **Reads your meetings automatically** from `meetings.csv`, including Outlook calendar exports.
- **Add timers by hand**, like `9:30 Standup`, `2pm Budget review` or `25m Focus`, or paste rows straight from Excel.
- **Repeating tasks** that stay out of sight until they're due, then chime and pop up until you snooze them or check them off.

## Requirements

- Windows 10 or 11
- Microsoft Edge
- Windows PowerShell 5.1 (included with Windows)
- `msg.exe` for the pop-ups (included with Windows Pro and Enterprise). To check that it works, open Command Prompt and run `msg %USERNAME% test`. A small message box should appear.
- OneDrive, if you use the default folder

## Installation

### Option A: the default folder (recommended)

The shortcut is already set up for this folder:

```
%OneDrive%\apps\timer\
```

1. Download `PieTimers.zip` from the [latest release](https://github.com/kennatom/pie-timers/releases/latest). Before you extract it, right-click the zip, choose **Properties**, check **Unblock** if it's there, and click **OK**. That stops Windows from treating the extracted files as downloaded from the internet.
2. Extract the zip into `apps\timer` in your OneDrive. Make sure the files land directly in that folder, not in an extra subfolder like `apps\timer\timer\`. You should end up with:

   ```
   apps\timer\
     Pie Timers.lnk        the shortcut
     meetings.csv          your meeting list
     README.md
     LICENSE
     app\                  the program files; you won't need to open this folder
   ```

   Your tasks are saved in `pie-tasks.csv` next to `meetings.csv` once you add some.
3. Double-click the **Pie Timers** shortcut. The timer window opens, and the pop-up alerts start running in the background.

That's it. You can copy or move the shortcut anywhere you like, such as your desktop or the Start menu, and it'll keep working.

> [!TIP]
> To check where `%OneDrive%` points on your PC, type `%OneDrive%` into the File Explorer address bar and press Enter. If it opens a different OneDrive than the one you used (for example a personal one instead of your work one), use Option B.

### Option B: a folder of your choice

If you extract the files somewhere else, update the shortcut to point to that folder:

1. Right-click the shortcut and choose **Properties**.
2. In **Target**, replace `%OneDrive%\apps\timer` with your folder, keeping `\app\PieTimers-Popup.ps1` at the end and the quotation marks around the path. For example:

   ```
   C:\Windows\System32\WindowsPowerShell\v1.0\powershell.exe -NoProfile -NonInteractive -WindowStyle Hidden -ExecutionPolicy Bypass -File "C:\Tools\PieTimers\app\PieTimers-Popup.ps1"
   ```

3. If the icon shows as blank, click **Change Icon** and select `PieTimers.ico` from the `app` folder.
4. Click **OK**.

### Start it automatically when you sign in

1. Press **Win + R**, type `shell:startup`, and press Enter.
2. Copy the **Pie Timers** shortcut into the folder that opens.

## Using Pie Timers

### Starting and stopping

- **To start,** double-click the **Pie Timers** shortcut. It opens the timer window and starts the pop-up alerts. Running it again restarts the alerts without opening a second window.
- **To stop,** close the timer window. The pop-up alerts stop on their own within about 30 seconds, or about 2 minutes if you close the window right after opening it.

> [!NOTE]
> Click once anywhere in the timer window after it opens. Browsers don't allow sound until you've clicked on the page.

### The timer window

- **The dial** shows your next meeting. The big number is the time left, and the time under it is when the meeting starts.
- **The bars** show all your timers. Click one to show it on the dial, and click **Back to next** to go back.
- **The speaker button** turns the chime on or off.
- **When a timer reaches zero**, the dial pulses red and shows **tap to clear**. Click the dial to stop the chime.

### Adding and removing timers

Click **+** to open the timer panel.

- **Type a timer** and press Enter, one per line:

  | You type | You get |
  | --- | --- |
  | `9:30 Standup` | Standup at 9:30 |
  | `2pm Budget review` | Budget review at 2:00 PM |
  | `14:00 Design sync` | Design sync at 2:00 PM |
  | `25m Focus` | A 25-minute countdown |
  | `1h 30m Deep work` | A 90-minute countdown |

  A time from 1 to 6 with no AM or PM is read as afternoon, so `3:00 Review` means 3:00 PM. Write `03:00` if you really mean 3:00 AM.

- **Paste rows from Excel**, or click **Load Excel or CSV** to load a file. You can also drop a file onto the window.
- **Remove a timer** with the **×** next to it, or click **Clear all**. A meeting you remove stays removed, even though it's still in `meetings.csv`. To get it back, type it in again.
- **Choose when meeting timers end** with the lead-time setting. By default they end 2 minutes before the meeting starts, so you have time to join.

Each change is passed to the pop-up alerts about a second after you make it: the title bar shows "Saving timers..." for a moment, then **Saved for the pop-up alerts** appears under the bars. Click **Done** when you're finished.

## Repeating tasks

Tasks are reminders for things you do on a schedule, like submitting a timesheet every Friday at 4:30 PM. Unlike meetings, they never appear on the dial or in the bars. You only see them when they're due.

### Adding a task

1. Click the **checklist button** in the title bar, next to **+**.
2. Click **New task** and enter a name and a time.
3. Choose how it repeats: **Once**, **Daily**, **Weekdays**, **Weekly** (pick the days), **Monthly** or **Yearly**. Daily, weekly, monthly and yearly tasks can also repeat every 2, 3 or more days, weeks, months or years.
4. Choose a start date (or the date, for a one-time task) and click **Save**.

The panel tells you when the task will first remind you. If you save a repeating task after its time has already passed today, the first reminder is the next one, so it doesn't go off straight away.

### When a task is due

- A chime plays and a Windows pop-up appears, like for a meeting, with no early warning.
- The timer window shows the task with three snooze buttons:
  - **Snooze** snoozes it for 9 minutes and opens the task list, so you can check it off if you've done it.
  - **30m** and **1h** snooze it for longer and take you back to the timer.
- A task is only marked done when you check it off in the task list. Nothing on the alert does that for you.
- If you only click OK on the pop-up, or click **Hide** in the timer window, the task reminds you again every 30 minutes until you snooze it or check it off.
- The checklist button shows how many tasks are due.

### Checking a task off early

Click the circle next to a task in the Tasks panel. That marks its next occurrence done, so the alarm won't go off. Use **Undo** if you click by mistake.

### Days you weren't working

If you miss a task, for example because you were out, it shows as **Overdue since** the first day you missed. Several missed days collapse into one entry, like Microsoft To Do. Check it off in the task list to clear the missed days and move on to its next occurrence.

### Where tasks are saved

Tasks are saved in `pie-tasks.csv` in the timer folder, so they're backed up with your OneDrive. You can open it in Excel to review or edit your tasks. Make edits while Pie Timers is closed, and keep the column names as they are; the timer window picks up your changes the next time it opens.

## Your meeting list (meetings.csv)

Pie Timers reads `meetings.csv` from the timer folder (the top folder, not `app`):

- **The timer window** loads it each time it opens.
- **The pop-up alerts** check it every 15 seconds and pick up changes on their own.

The package includes a sample `meetings.csv`. Replace it with your own.

**The simplest format** is a name and a time on each row:

```csv
Subject,Start Time
Standup,9:30 AM
Budget review,2:00 PM
```

**Outlook calendar exports work as they are.** In classic Outlook, go to **File > Open & Export > Import/Export > Export to a file > Comma Separated Values**, choose your calendar and a date range, and save the file as `meetings.csv` in the timer folder. Pie Timers uses the Subject, Start Date and Start Time columns and ignores the rest. All-day events are skipped.

Meetings that have already started are skipped.

## Options

Add any of these to the end of the **Pie Timers** shortcut's Target, after `PieTimers-Popup.ps1"`. For example: `... PieTimers-Popup.ps1" -LeadMinutes 5 -WindowWidth 280 -WindowHeight 460`

| Option | Default | What it does |
| --- | --- | --- |
| `-LeadMinutes 5` | `2` | Minutes before each meeting in meetings.csv to alert. Set it to match the lead-time setting in the timer window. |
| `-WindowWidth 280` | `240` | Timer window width. Use `0` to let Edge remember the size you last dragged it to. |
| `-WindowHeight 460` | `325` | Timer window height. |
| `-WindowLeft 1600 -WindowTop 560` | not set | Where the timer window opens, measured from the top-left corner of the screen. |
| `-NoTimer` | off | Start the pop-up alerts without opening the timer window. With no window to watch, they keep running until you stop them with the `-Stop` command below. |
| `-EdgeProfile "C:\path"` | `%LOCALAPPDATA%\PieTimers` | The folder where Edge keeps the timer window's settings. The script's working files go in a `state` folder inside it. |
| `-DataFolder "C:\path"` | the folder above `app` | Where `meetings.csv` and `pie-tasks.csv` live. |

These are useful for checking things from a PowerShell window:

```powershell
# Show which meetings it found and when each alert will appear
powershell -NoProfile -ExecutionPolicy Bypass -File "$env:OneDrive\apps\timer\app\PieTimers-Popup.ps1" -List

# Stop the pop-up alerts right away
powershell -NoProfile -ExecutionPolicy Bypass -File "$env:OneDrive\apps\timer\app\PieTimers-Popup.ps1" -Stop

# Show a sample pop-up right now
powershell -NoProfile -ExecutionPolicy Bypass -File "$env:OneDrive\apps\timer\app\PieTimers-Popup.ps1" -Test
```

## Troubleshooting

**Nothing happens when I double-click the shortcut.**
Check the path in the shortcut's Target (see [Option B](#option-b-a-folder-of-your-choice)). Then run the `-List` command above in a PowerShell window. It shows any error on screen, plus the data and working folders it's using. Double-clicking `PieTimers-Popup.ps1` itself won't run it; always use the shortcut.

**The timer window doesn't show my meetings.**
Open the timer window with the **Pie Timers** shortcut, not by double-clicking `pie-timers.html`. The shortcut starts Edge with the setting that lets the page read `meetings.csv`. Also check that the file is named exactly `meetings.csv` and is in the timer folder, not inside `app`.

**There's no chime.**
Click once inside the timer window, and check that the speaker button isn't turned off.

**No pop-up appeared.**
Run `msg %USERNAME% test` in Command Prompt. If that fails, pop-ups are turned off on your PC. Otherwise, open the log: type `%LOCALAPPDATA%\PieTimers\state` into the File Explorer address bar and open `PieTimers-Popup.log`. It records when the script started, which meetings it loaded and every alert it showed.

**"The pop-up script did not pick up the list."**
The pop-up alerts aren't running. Double-click **Pie Timers**, then click **+** and **Done** again.

**A task didn't pop up.**
Tasks reach the pop-up script when you save them. If the line under the bars says "The pop-up script did not pick up your tasks", start Pie Timers with its shortcut. The timer window still chimes and shows due tasks on its own. The `-List` command shows the task alerts the script knows about for today.

**The pop-up alerts keep going after I close the timer window.**
Give it about 30 seconds, or about 2 minutes if the window was only just opened. If "Windows PowerShell" is still in Task Manager after that, end it there or run the `-Stop` command from [Options](#options), and send the last lines of `PieTimers-Popup.log` (in `%LOCALAPPDATA%\PieTimers\state`) to whoever maintains your copy.

**The window opens at the wrong size.**
Use the `-WindowWidth` and `-WindowHeight` options.

## How it works

Pie Timers has two parts, in the `app` folder:

- **`pie-timers.html`**: the timer window. It's an ordinary web page that Edge shows in a small window with no tabs or toolbar.
- **`PieTimers-Popup.ps1`**: a PowerShell script that runs hidden in the background. It opens the timer window, watches your meeting list and shows the Windows pop-ups.

```
meetings.csv ─────────────┬──────────────► pie-timers.html (timer window)
                          │                       │
                          ▼                       │ your list, passed through
               PieTimers-Popup.ps1 ◄──────────────┘ the window title
                          │
                          ├──► pie-tasks.csv       (your tasks, in the timer folder)
                          ├──► state\ files        (this PC's working files)
                          └──► msg.exe pop-up when a meeting is due
```

Some details, mostly for IT:

- **Separate Edge profile:** the timer window runs in its own Edge profile at `%LOCALAPPDATA%\PieTimers`, started with `--allow-file-access-from-files` so the page can read `meetings.csv`, `pie-tasks.csv` and the script's confirmations. The setting applies only to that profile, not to your regular Edge. The script tells the page where those files are in the page's address.
- **Saving your list:** on many work PCs, web pages can't save files. So whenever you change your timers, the page passes the list to the script through its window title, and the script writes `pie-timers-list.csv`. The script uses whichever is newer, `meetings.csv` or your saved list. The list also records the timers you deleted. When the timer window opens, it reads the list back: timers you typed come back, and meetings you deleted stay deleted even though they're still in `meetings.csv`. That works even if Edge clears its own storage when it closes (some work PCs are set up that way).
- **Saving tasks:** tasks travel the same way. The script writes them to `pie-tasks.csv` and keeps today's task alerts in `pie-task-alerts.csv`, so a restarted script still knows what's due. The timer window works out the repeat schedule and resends today's alerts whenever something changes and each new day.
- **PowerShell restrictions:** the script uses only built-in PowerShell commands and `msg.exe`, so it works in Constrained Language mode. `-ExecutionPolicy Bypass` in the shortcut applies only to this one script.
- **Where files go:** your data stays in the timer folder in OneDrive, so it's backed up and you can edit it in Excel: `meetings.csv` and `pie-tasks.csv`. The script's working files belong to one PC, so they're kept out of OneDrive, in `%LOCALAPPDATA%\PieTimers\state`: `PieTimers-Popup.log`, `PieTimers-Popup.pid`, `pie-timers-list.csv`, `pie-timers-ack.txt` and `pie-task-alerts.csv`. That keeps OneDrive from syncing them constantly and lets you run Pie Timers on two PCs at once. They're safe to delete while Pie Timers isn't running.

## Uninstalling

1. Close the timer window. The pop-up alerts stop on their own.
2. Delete the timer folder (`apps\timer` in your OneDrive, or wherever you put it). Keep a copy of `pie-tasks.csv` first if you want your tasks.
3. Delete `%LOCALAPPDATA%\PieTimers` (the timer window's Edge profile and the script's working files).
4. Remove the shortcut from `shell:startup` and anywhere else you copied it.

## Files in this package

| File | What it is |
| --- | --- |
| `Pie Timers.lnk` | Shortcut that starts everything |
| `meetings.csv` | A sample meeting list. Replace it with your own. |
| `README.md` | This file |
| `LICENSE` | The MIT License |
| `app\pie-timers.html` | The timer window |
| `app\PieTimers-Popup.ps1` | The background script that opens the timer window and shows pop-up alerts |
| `app\PieTimers.ico` | Icon for the shortcut |

Versions: timer window build 2026-12-15c, pop-up script v1.13.

## License

Released under the [MIT License](LICENSE). You're free to use, copy, change and share Pie Timers, as long as the copyright notice and license text stay with it. It comes with no warranty.
