<#
  PieTimers-Popup.ps1  -  companion to Pie Timers (msg pop-up version)

  Folders:
    ...\timer\app\                 this script, pie-timers.html, PieTimers.ico
    ...\timer\                      your data: meetings.csv, pie-tasks.csv
    %LOCALAPPDATA%\PieTimers\state\  this PC's working files: log, pid, saved list, task alerts, confirmations
  If this script isn't in a folder named "app", your data is read from the script's own folder.

  Opens the Pie Timers window if it isn't open yet, then watches meetings.csv and the list you
  save in the timer window, using whichever is newer. When you click Done, the page puts its list
  in its window title for a moment; this script reads it, writes pie-timers-list.csv, and confirms
  in pie-timers-ack.txt. The page reads that list back at launch to restore the timers you
  typed and keep deleted ones deleted, in case Edge has cleared its own storage. When a meeting is due, it pops up a Windows
  message box (msg.exe) that stays on screen until you click OK.
  Tasks: the page hands over its repeating tasks the same way. This script saves them in
  pie-tasks.csv, keeps today's alerts in pie-task-alerts.csv, and pops up when a task is due and
  every 30 minutes after that until the task is checked off or snoozed in the page.
  Starting it ends any copy that is already running, and closing the timer window ends it too
  (within about 30 seconds), unless it was started with -NoTimer.
  Written to work in PowerShell's Constrained Language mode: core types and cmdlets only,
  no [pscustomobject], Add-Type, or .NET classes.

  Run at sign-in (shortcut in the Startup folder):
    powershell.exe -NoProfile -NonInteractive -WindowStyle Hidden -ExecutionPolicy Bypass -File "<path>\PieTimers-Popup.ps1"

  Other switches:
    -Test          pop up a sample alert now, then exit
    -List          print the meeting and task alerts it knows about, then exit
    -Stop          stop the copy running in the background
    -LeadMinutes   minutes before the start time to alert (default 2, match Pie Timers)
    -NoTimer       don't open the Pie Timers window, and keep running without it
    -EdgeProfile   Edge data folder for the timer window (default %LOCALAPPDATA%\PieTimers)
    -WindowWidth   timer window width  (default 240; 0 lets Edge decide)
    -WindowHeight  timer window height (default 325)
    -WindowLeft    timer window position from the left edge of the screen (optional)
    -WindowTop     timer window position from the top edge of the screen (optional)
    -DataFolder    folder holding meetings.csv and pie-tasks.csv (default: see Folders above)

  A log is kept in PieTimers-Popup.log in %LOCALAPPDATA%\PieTimers\state.
#>
[CmdletBinding()]
param(
    [int]$LeadMinutes = 2,
    [string]$CsvPath = '',
    [switch]$Test,
    [switch]$List,
    [switch]$Stop,
    [switch]$NoTimer,
    [string]$EdgeProfile = '',
    [int]$WindowWidth = 240,
    [int]$WindowHeight = 325,
    [int]$WindowLeft = -1,
    [int]$WindowTop = -1,
    [string]$DataFolder = ''
)

$Here = $PSScriptRoot
if (-not $Here) { $Here = (Get-Location).Path }
# Program files live in ...\app; your data one folder up; this PC's working files in AppData.
if (-not $DataFolder) {
    if ((Split-Path -Path $Here -Leaf) -eq 'app') { $DataFolder = Split-Path -Path $Here -Parent } else { $DataFolder = $Here }
}
if (-not $EdgeProfile) { $EdgeProfile = Join-Path $env:LOCALAPPDATA 'PieTimers' }
$StateDir = Join-Path $EdgeProfile 'state'
if (-not (Test-Path -LiteralPath $StateDir)) { New-Item -ItemType Directory -Path $StateDir -Force | Out-Null }
if (-not $CsvPath) { $CsvPath = Join-Path $DataFolder 'meetings.csv' }
$LogPath = Join-Path $StateDir 'PieTimers-Popup.log'
$PidPath = Join-Path $StateDir 'PieTimers-Popup.pid'
$GraceMinutes = 5        # still alert if the PC wakes up to 5 minutes after a meeting started
$KeepSeconds  = 43200    # how long a message box waits for OK before Windows removes it (12 hours)

function Write-Log([string]$Message) {
    try {
        $item = Get-Item -LiteralPath $LogPath -ErrorAction SilentlyContinue
        if ($item -and $item.Length -gt 200KB) { Remove-Item -LiteralPath $LogPath -ErrorAction SilentlyContinue }
        Add-Content -LiteralPath $LogPath -Value ('{0:yyyy-MM-dd HH:mm:ss}  {1}' -f (Get-Date), $Message)
    } catch { }
}

# ---------------------------------------------------------------- msg.exe
$MsgExe = Join-Path $env:windir 'System32\msg.exe'
if (-not (Test-Path -LiteralPath $MsgExe)) {
    # a 32-bit PowerShell can't see System32\msg.exe directly
    $alt = Join-Path $env:windir 'Sysnative\msg.exe'
    if (Test-Path -LiteralPath $alt) { $MsgExe = $alt }
}

function Send-Alert([string]$Text, [int]$Seconds = $KeepSeconds) {
    try {
        & $MsgExe $env:USERNAME "/TIME:$Seconds" $Text
        if ($LASTEXITCODE -ne 0) { Write-Log "msg.exe returned $LASTEXITCODE" }
    } catch {
        Write-Log "Could not run msg.exe: $($_.Exception.Message)"
    }
}

# ---------------------------------------------------------------- one copy at a time
function Get-RunningCopy {
    if (-not (Test-Path -LiteralPath $PidPath)) { return $null }
    $old = Get-Content -LiteralPath $PidPath -ErrorAction SilentlyContinue | Select-Object -First 1
    if (-not ("$old" -match '^\d+$')) { return $null }
    $p = Get-Process -Id ([int]$old) -ErrorAction SilentlyContinue
    if ($p -and $p.ProcessName -match 'powershell|pwsh') { return $p }
    return $null
}

if ($Stop) {
    Write-Log 'Stop requested.'
    $hadFile = Test-Path -LiteralPath $PidPath
    $p = Get-RunningCopy
    # The background copy checks this file every 5 seconds and exits once it's gone,
    # so removing it stops the watcher even if the process can't be found or ended directly.
    Remove-Item -LiteralPath $PidPath -Force -ErrorAction SilentlyContinue
    $how = 'process not found'
    if ($p) {
        try { Stop-Process -Id $p.Id -Force -ErrorAction Stop; $how = "ended process $($p.Id)" }
        catch { $how = "could not end process $($p.Id), it will exit within 5 seconds: $($_.Exception.Message)" }
    }
    $note = 'Pie Timers alerts were not running.'
    if ($p -or $hadFile) { $note = 'Pie Timers alerts stopped.' }
    Write-Log ('{0} (pid file found: {1}; {2})' -f $note, $hadFile, $how)
    Write-Host $note
    Send-Alert $note 15
    exit 0
}

# ---------------------------------------------------------------- reading meetings.csv
# Same rules as Pie Timers: the first time in a row is the start, the first date-only cell is its date,
# the first cell with words in it is the name. "9:30" with no AM/PM and an hour of 1-6 means afternoon.
$TimeRx = '(?i)\b(?:(?<h>\d{1,2}):(?<m>\d{2})(?::(?<s>\d{2}))?(?:\s*(?<p>[ap])\.?m\.?)?|(?<h>\d{1,2})\s*(?<p>[ap])\.?m\.?)(?!\w)'
$DateRx = '\b(?:(?<y>\d{4})-(?<mo>\d{1,2})-(?<d>\d{1,2})|(?<mo>\d{1,2})/(?<d>\d{1,2})/(?<y>\d{2,4}))(?!\d)'

function Get-RowMeeting($Cells, [datetime]$Now) {
    $time = $null; $timeDate = $null; $dateOnly = $null; $name = ''
    foreach ($raw in $Cells) {
        if ($null -eq $raw) { continue }
        $s = ([string]$raw) -replace '(\d)T(\d)', '$1 $2'
        if ($s.Trim().Length -eq 0) { continue }

        $cellDate = $null
        if ($s -match $DateRx) {
            $y = [int]$Matches['y']; if ($y -lt 100) { $y += 2000 }
            try { $cellDate = (Get-Date -Year $y -Month ([int]$Matches['mo']) -Day ([int]$Matches['d'])).Date } catch { $cellDate = $null }
            $s = $s.Replace($Matches[0], ' ')
        }

        $rest = $s
        $scan = $s
        $cellTime = $null
        for ($n = 0; $n -lt 10 -and ($scan -match $TimeRx); $n++) {
            $hit = $Matches[0]
            $scan = $scan.Replace($hit, ' ')
            $h = [int]$Matches['h']
            $mi = 0; if ($Matches['m']) { $mi = [int]$Matches['m'] }
            if ($h -gt 23 -or $mi -gt 59) { continue }
            if ($null -eq $cellTime) {
                $sec = 0; if ($Matches['s']) { $sec = [int]$Matches['s'] }
                $mer = ''; if ($Matches['p']) { $mer = ([string]$Matches['p']).ToLower() }
                $exact = (([string]$Matches['h']).Length -eq 2 -and ([string]$Matches['h']).StartsWith('0'))
                if ($mer -eq 'p') { $h = ($h % 12) + 12 }
                elseif ($mer -eq 'a') { $h = $h % 12 }
                elseif (-not $exact -and $h -ge 1 -and $h -le 6) { $h += 12 }
                $cellTime = New-TimeSpan -Hours $h -Minutes $mi -Seconds $sec
            }
            $rest = $rest.Replace($hit, ' ')
        }

        if ($null -ne $cellTime) {
            if ($null -eq $time) { $time = $cellTime; $timeDate = $cellDate }
        } elseif ($null -ne $cellDate -and $null -eq $dateOnly) {
            $dateOnly = $cellDate
        }

        $r = ($rest -replace '\s+', ' ').Trim()
        $r = $r -replace '^[\s\-\u2013\u2014:,;|@]+|[\s\-\u2013\u2014:,;|@]+$', ''
        $r = $r -replace '^(at|to|from|until)\s+', '' -replace '\s+(at|to|from|until|@)$', ''
        if (-not $name -and $r -match '\p{L}') { $name = $r.Trim() }
    }

    if ($null -eq $time) { return $null }
    $day = $timeDate
    if ($null -eq $day) { $day = $dateOnly }
    if ($null -ne $day) {
        if ($time.TotalSeconds -eq 0) { return $null }   # all-day events export with a 12:00 AM start
        $start = $day.Date + $time
    } else {
        $start = $Now.Date + $time
        if ($start -lt $Now.AddHours(-12)) { $start = $start.AddDays(1) }
    }
    if (-not $name) { $name = 'Meeting' }
    if ($name.Length -gt 120) { $name = $name.Substring(0, 117) + '...' }
    return @{
        Name  = $name
        Start = $start
        Alert = $start.AddMinutes(-$LeadMinutes)
        Key   = '{0}|{1:yyyy-MM-dd HH:mm:ss}' -f $name, $start
    }
}

function Get-Meetings([string]$Path) {
    if (-not $Path -or -not (Test-Path -LiteralPath $Path)) { return @() }
    $enc = 'UTF8'
    $raw = Get-Content -LiteralPath $Path -Raw -Encoding UTF8
    if (-not $raw) { return @() }
    if ($raw.Contains([string][char]0xFFFD)) {
        # not valid UTF-8: read it the way Outlook and Excel usually write it
        $enc = 'Default'
        $raw = Get-Content -LiteralPath $Path -Raw -Encoding Default
    }
    $first = ($raw -split "`r?`n", 2)[0]
    $delim = ','
    $best = ($first -split ',').Count
    foreach ($c in @("`t", ';')) {
        $k = ($first -split $c).Count
        if ($k -gt $best) { $best = $k; $delim = $c }
    }
    $hdr = 1..80 | ForEach-Object { "c$_" }
    $rows = Import-Csv -LiteralPath $Path -Delimiter $delim -Header $hdr -Encoding $enc

    $now = Get-Date
    $seen = @{}
    $out = @()
    $leadCol = -1
    $srcCol = -1
    $isFirst = $true
    foreach ($row in $rows) {
        $cells = @()
        foreach ($col in $hdr) {
            $v = $row.$col
            if ($null -ne $v) { $cells += [string]$v }
        }
        if ($isFirst) {
            # the timer page's saved list says how early to alert for each row
            $isFirst = $false
            for ($i = 0; $i -lt $cells.Count; $i++) { if ($cells[$i].Trim() -eq 'AlertMinutesBefore') { $leadCol = $i } }
            if ($leadCol -ge 0) { for ($i = 0; $i -lt $cells.Count; $i++) { if ($cells[$i].Trim() -eq 'Source') { $srcCol = $i } } }
        }
        # the saved list's Source column (typed/file/removed) isn't part of the meeting;
        # removed rows are timers deleted in the timer window, so they never alert
        if ($srcCol -ge 0 -and $cells.Count -gt $srcCol) {
            if ($cells[$srcCol].Trim() -eq 'removed') { continue }
            $cells[$srcCol] = ''
        }
        $m = Get-RowMeeting $cells $now
        if ($null -eq $m -or $seen.ContainsKey($m.Key)) { continue }
        if ($leadCol -ge 0 -and $cells.Count -gt $leadCol -and $cells[$leadCol] -match '^\s*\d+\s*$') {
            $m['Alert'] = $m.Start.AddMinutes(0 - [int]$cells[$leadCol])
        }
        if ($m.Start -lt $now.AddMinutes(-$GraceMinutes)) { continue }
        $seen[$m.Key] = $true
        $out += ,$m
    }
    return @($out | Sort-Object { $_.Alert })
}

# ---------------------------------------------------------------- where the meetings come from
$ExportName = 'pie-timers-list'
$ListPath = Join-Path $StateDir "$ExportName.csv"
$AckPath  = Join-Path $StateDir 'pie-timers-ack.txt'

# Use whichever is newer: meetings.csv or the list you last saved in the timer window.
function Get-Source {
    $csv = Get-Item -LiteralPath $CsvPath -ErrorAction SilentlyContinue
    $exp = Get-Item -LiteralPath $ListPath -ErrorAction SilentlyContinue
    if ($exp -and (-not $csv -or $exp.LastWriteTime -gt $csv.LastWriteTime)) { return @{ Path = $exp.FullName; Stamp = $exp.LastWriteTime } }
    if ($csv) { return @{ Path = $csv.FullName; Stamp = $csv.LastWriteTime } }
    return $null
}

function Format-AlertText($m, [datetime]$Now) {
    $d = $m.Start - $Now
    if ($d.TotalSeconds -le 0) {
        return ('{0} started at {1:h:mm tt}. Click OK to dismiss.' -f $m.Name, $m.Start)
    }
    $mins = $d.Days * 1440 + $d.Hours * 60 + $d.Minutes
    if ($d.Seconds -gt 0) { $mins++ }
    return ('{0} starts at {1:h:mm tt} (in {2} min). Click OK to dismiss.' -f $m.Name, $m.Start, $mins)
}

# ---------------------------------------------------------------- tasks
$TasksPath = Join-Path $DataFolder 'pie-tasks.csv'
$TaskAlertsPath = Join-Path $StateDir 'pie-task-alerts.csv'
$TaskRepeatMinutes = 30
$script:TaskAlerts = @()
$script:TaskFired = @{}

function ConvertFrom-Escaped([string]$Text) {
    return $Text.Replace('%3B', ';').Replace('%7C', '|').Replace('%23', '#').Replace('%25', '%')
}
function ConvertTo-CsvField([string]$Text) {
    return '"' + $Text.Replace('"', '""') + '"'
}

# Today's task alerts survive a restart of this script.
function Import-TaskAlerts {
    if (-not (Test-Path -LiteralPath $TaskAlertsPath)) { return }
    try {
        $list = @()
        foreach ($r in @(Import-Csv -LiteralPath $TaskAlertsPath -Encoding UTF8)) {
            if (-not $r.Id) { continue }
            $list += ,@{ Id = [string]$r.Id; Name = [string]$r.Name; From = [datetime]([string]$r.'Alert from'); Label = [string]$r.Label }
        }
        $script:TaskAlerts = $list
    } catch {
        Write-Log "Could not read pie-task-alerts.csv: $($_.Exception.Message)"
    }
}

# Hand-off from the page: "<tasks>#<alerts>" after the id.
#   tasks:  name|time|repeat|every|days|starts|done through|snoozed until|id  (joined with ;)
#   alerts: id|name|yyyyMMddHHmmss|label
function Save-TaskHandoff($h) {
    $parts = $h.Rows -split '#'
    $defs = ''
    $alerts = ''
    if ($parts.Count -ge 1) { $defs = $parts[0] }
    if ($parts.Count -ge 2) { $alerts = $parts[1] }

    $lines = @('Name,Time,Repeat,Every,Days,Starts,Done through,Snoozed until,Id')
    foreach ($r in ($defs -split ';')) {
        if (-not $r) { continue }
        $cells = @()
        foreach ($f in ($r -split '\|')) { $cells += (ConvertTo-CsvField (ConvertFrom-Escaped $f)) }
        $lines += ($cells -join ',')
    }
    Set-Content -LiteralPath $TasksPath -Value $lines -Encoding UTF8

    $list = @()
    $alines = @('Id,Name,Alert from,Label')
    foreach ($r in ($alerts -split ';')) {
        if (-not $r) { continue }
        $f = $r -split '\|'
        if ($f.Count -lt 4) { continue }
        if (-not ($f[2] -match '^(\d{4})(\d{2})(\d{2})(\d{2})(\d{2})(\d{2})$')) { continue }
        $fromText = '{0}-{1}-{2} {3}:{4}:{5}' -f $Matches[1], $Matches[2], $Matches[3], $Matches[4], $Matches[5], $Matches[6]
        $a = @{ Id = (ConvertFrom-Escaped $f[0]); Name = (ConvertFrom-Escaped $f[1]); From = [datetime]$fromText; Label = (ConvertFrom-Escaped $f[3]) }
        $list += ,$a
        $alines += ((ConvertTo-CsvField $a.Id), (ConvertTo-CsvField $a.Name), $fromText, (ConvertTo-CsvField $a.Label)) -join ','
    }
    Set-Content -LiteralPath $TaskAlertsPath -Value $alines -Encoding UTF8
    $script:TaskAlerts = $list
    Set-Content -LiteralPath $AckPath -Value $h.Id -Encoding ASCII
    Write-Log ('Saved {0} task(s) and {1} task alert(s) for today from the timer page' -f ($lines.Count - 1), $list.Count)
}

# Pop up for each task when it's due, then every 30 minutes until the page says it's handled.
function Invoke-TaskAlerts([datetime]$Now) {
    $due = @()
    foreach ($a in $script:TaskAlerts) {
        if ($Now -lt $a.From) { continue }
        $mins = ($Now - $a.From).TotalMinutes
        $k = [int](($mins - ($mins % $TaskRepeatMinutes)) / $TaskRepeatMinutes)
        $key = '{0}|{1:yyyyMMddHHmmss}' -f $a.Id, $a.From
        if ($script:TaskFired.ContainsKey($key) -and $script:TaskFired[$key] -ge $k) { continue }
        $script:TaskFired[$key] = $k
        $due += ,$a
    }
    if ($due.Count -eq 0) { return }
    if ($due.Count -eq 1) {
        $text = 'Task {0}: {1}. Mark it done or snooze it in Pie Timers. Click OK to dismiss.' -f $due[0].Label, $due[0].Name
    } else {
        $items = @()
        foreach ($a in $due) { $items += ('{0} ({1})' -f $a.Name, $a.Label) }
        $text = 'Tasks due: {0}. Mark them done or snooze them in Pie Timers. Click OK to dismiss.' -f ($items -join '; ')
    }
    if ($text.Length -gt 250) {
        $text = '{0} tasks are due. Open Pie Timers to mark them done or snooze them. Click OK to dismiss.' -f $due.Count
    }
    $names = @()
    foreach ($a in $due) { $names += $a.Name }
    Write-Log ('Task alert: {0}' -f ($names -join '; '))
    Send-Alert $text
}

# ---------------------------------------------------------------- -List and -Test
$ScriptVersion = 'v1.13'
if ($List -or $Test) { Write-Host ('Pie Timers pop-up script {0} (msg version)' -f $ScriptVersion) }
if ($List) {
    Write-Host ('Data folder:   {0}' -f $DataFolder)
    Write-Host ('Working files: {0}' -f $StateDir)
    $src = Get-Source
    if (-not $src) {
        Write-Host 'Neither meetings.csv nor a saved pie-timers-list.csv was found.'
    } else {
        Write-Host ('Reading {0}' -f $src.Path)
        $all = @(Get-Meetings $src.Path)
        if ($all.Count -eq 0) { Write-Host 'No upcoming meetings found.' }
        foreach ($m in $all) { Write-Host ('  {0,-40} starts {1:ddd h:mm tt}   alert {2:h:mm tt}' -f $m.Name, $m.Start, $m.Alert) }
    }
    Import-TaskAlerts
    if ($script:TaskAlerts.Count -eq 0) { Write-Host 'No task alerts for today.' }
    else {
        Write-Host 'Task alerts:'
        foreach ($a in $script:TaskAlerts) { Write-Host ('  {0,-40} {1}   alert from {2:ddd h:mm tt}' -f $a.Name, $a.Label, $a.From) }
    }
    exit 0
}

if ($Test) {
    $sample = @{ Name = 'Sample meeting'; Start = (Get-Date).AddMinutes($LeadMinutes) }
    Send-Alert (Format-AlertText $sample (Get-Date))
    Write-Host 'Sent a sample alert.'
    exit 0
}

# ---------------------------------------------------------------- the Pie Timers window
# Open only if no Edge window is already running with this profile (a background Edge with no window doesn't count).
function Test-TimerOpen {
    try {
        $want = $EdgeProfile.ToLower()
        foreach ($p in @(Get-CimInstance -ClassName Win32_Process -Filter "Name = 'msedge.exe'" -ErrorAction Stop)) {
            $cl = ("$($p.CommandLine)").ToLower()
            if ($cl.Contains($want) -and -not $cl.Contains('--type=')) {
                $gp = Get-Process -Id $p.ProcessId -ErrorAction SilentlyContinue
                if ($gp -and ("$($gp.MainWindowTitle)").Length -gt 0) { return $true }
            }
        }
    } catch {
        Write-Log "Could not check for an open timer window: $($_.Exception.Message)"
    }
    return $false
}

# file:///C:/Path%20With%20Spaces/ for a folder or file on this PC
function ConvertTo-FileUrl([string]$Path, [switch]$Folder) {
    $u = 'file:///' + (($Path -replace '\\', '/') -replace '%', '%25' -replace ' ', '%20' -replace '#', '%23')
    if ($Folder -and -not $u.EndsWith('/')) { $u += '/' }
    return $u
}
# Make a value safe inside the page address's ?name=value part.
function ConvertTo-QueryValue([string]$Text) {
    return ($Text -replace '%', '%25' -replace '&', '%26' -replace '\+', '%2B')
}

function Open-Timer {
    $html = Join-Path $Here 'pie-timers.html'
    if (-not (Test-Path -LiteralPath $html)) { Write-Log "pie-timers.html is not in $Here, so the timer window was not opened."; return }
    $edge = $null
    $candidates = @()
    if (${env:ProgramFiles(x86)}) { $candidates += (Join-Path ${env:ProgramFiles(x86)} 'Microsoft\Edge\Application\msedge.exe') }
    if ($env:ProgramFiles) { $candidates += (Join-Path $env:ProgramFiles 'Microsoft\Edge\Application\msedge.exe') }
    foreach ($c in $candidates) { if (Test-Path -LiteralPath $c) { $edge = $c; break } }
    if (-not $edge) { Write-Log 'Microsoft Edge was not found, so the timer window was not opened.'; return }
    if (Test-TimerOpen) { Write-Log 'Timer window is already open.'; return }
    $url = (ConvertTo-FileUrl $html) + '?data=' + (ConvertTo-QueryValue (ConvertTo-FileUrl $DataFolder -Folder)) +
           '&state=' + (ConvertTo-QueryValue (ConvertTo-FileUrl $StateDir -Folder))
    $edgeArgs = '--user-data-dir="{0}" --no-first-run --allow-file-access-from-files --app="{1}"' -f $EdgeProfile, $url
    if ($WindowWidth -gt 0 -and $WindowHeight -gt 0) { $edgeArgs += (' --window-size={0},{1}' -f $WindowWidth, $WindowHeight) }
    if ($WindowLeft -ge 0 -and $WindowTop -ge 0) { $edgeArgs += (' --window-position={0},{1}' -f $WindowLeft, $WindowTop) }
    try {
        Start-Process -FilePath $edge -ArgumentList $edgeArgs
        Write-Log "Opened the timer window: $edgeArgs"
    } catch {
        Write-Log "Could not open the timer window: $($_.Exception.Message)"
    }
}

# ---------------------------------------------------------------- list handed over by the timer page
$script:TimerPid = $null
$script:TimerPidLooked = [datetime]::MinValue
$script:LastHandoff = ''

# The Edge process that owns the timer window: started with our profile, and not a helper (--type=).
function Find-TimerProcess {
    try {
        $want = $EdgeProfile.ToLower()
        foreach ($p in @(Get-CimInstance -ClassName Win32_Process -Filter "Name = 'msedge.exe'" -ErrorAction Stop)) {
            $cl = ("$($p.CommandLine)").ToLower()
            if ($cl.Contains($want) -and -not $cl.Contains('--type=')) { return [int]$p.ProcessId }
        }
    } catch { }
    return $null
}

# Title format: "Saving timers... #PTL1#<id>#name|yyyyMMddHHmmss|lead;name|..."
function Read-Handoff {
    if ($null -eq $script:TimerPid) {
        if (((Get-Date) - $script:TimerPidLooked).TotalSeconds -lt 20) { return $null }
        $script:TimerPidLooked = Get-Date
        $script:TimerPid = Find-TimerProcess
        if ($null -eq $script:TimerPid) { return $null }
    }
    $gp = Get-Process -Id $script:TimerPid -ErrorAction SilentlyContinue
    if (-not $gp) { $script:TimerPid = $null; return $null }
    $t = "$($gp.MainWindowTitle)"
    $kind = 'list'
    $i = $t.IndexOf('#PTL1#')
    if ($i -lt 0) { $kind = 'tasks'; $i = $t.IndexOf('#PTT1#') }
    if ($i -lt 0) { return $null }
    $rest = $t.Substring($i + 6)
    $j = $rest.IndexOf('#')
    if ($j -lt 1) { return $null }
    return @{ Kind = $kind; Id = $rest.Substring(0, $j); Rows = $rest.Substring($j + 1) }
}

# Source says where each timer came from: typed (in the timer window) or file, or removed for a
# timer you deleted (it never alerts). The page reads this list back at launch to restore typed
# timers and keep deleted ones deleted, in case Edge has cleared its own storage.
function Save-Handoff($h) {
    $lines = @('Subject,Start,AlertMinutesBefore,Source')
    $count = 0
    foreach ($r in ($h.Rows -split ';')) {
        if (-not $r) { continue }
        $f = $r -split '\|'
        if ($f.Count -lt 3) { continue }
        if (-not ($f[1] -match '^(\d{4})(\d{2})(\d{2})(\d{2})(\d{2})(\d{2})$')) { continue }
        $start = '{0}-{1}-{2} {3}:{4}:{5}' -f $Matches[1], $Matches[2], $Matches[3], $Matches[4], $Matches[5], $Matches[6]
        $name = $f[0].Replace('%3B', ';').Replace('%7C', '|').Replace('%23', '#').Replace('%25', '%')
        $lead = 0
        if ($f[2] -match '^\d+$') { $lead = [int]$f[2] }
        $src = ''
        if ($f.Count -ge 4) {
            if ($f[3] -eq 't') { $src = 'typed' }
            elseif ($f[3] -eq 'f') { $src = 'file' }
            elseif ($f[3] -eq 'r') { $src = 'removed' }
        }
        if ($src -ne 'removed') { $count++ }
        $lines += ('"{0}",{1},{2},{3}' -f $name.Replace('"', '""'), $start, $lead, $src)
    }
    Set-Content -LiteralPath $ListPath -Value $lines -Encoding UTF8
    Set-Content -LiteralPath $AckPath -Value $h.Id -Encoding ASCII
    Write-Log ('Saved {0} timer(s) from the timer page to {1}' -f $count, $ListPath)
}

# Is the timer window open? Checks the Edge process we already know about first, and only
# searches Edge's processes when that one is gone or has no window. If Windows can't answer,
# the window counts as open, so a failed check never stops the alerts.
function Test-TimerWindow {
    if ($null -ne $script:TimerPid) {
        $gp = Get-Process -Id $script:TimerPid -ErrorAction SilentlyContinue
        if ($gp -and ("$($gp.MainWindowTitle)").Length -gt 0) { return $true }
    }
    try {
        $want = $EdgeProfile.ToLower()
        foreach ($p in @(Get-CimInstance -ClassName Win32_Process -Filter "Name = 'msedge.exe'" -ErrorAction Stop)) {
            $cl = ("$($p.CommandLine)").ToLower()
            if ($cl.Contains($want) -and -not $cl.Contains('--type=')) {
                $gp = Get-Process -Id $p.ProcessId -ErrorAction SilentlyContinue
                if ($gp -and ("$($gp.MainWindowTitle)").Length -gt 0) { $script:TimerPid = [int]$p.ProcessId; return $true }
            }
        }
        return $false
    } catch {
        return $true
    }
}

# ---------------------------------------------------------------- replace any copy already running
function Stop-OtherCopies {
    $ended = @()
    try {
        foreach ($p in @(Get-CimInstance -ClassName Win32_Process -Filter "Name = 'powershell.exe' OR Name = 'pwsh.exe'" -ErrorAction Stop)) {
            if ($p.ProcessId -eq $PID) { continue }
            $cl = "$($p.CommandLine)"
            if ($cl -match 'PieTimers-(Popup|Alert)\.ps1' -and $cl -notmatch '\s-(Stop|List|Test)\b') {
                Stop-Process -Id $p.ProcessId -Force -ErrorAction SilentlyContinue
                $ended += $p.ProcessId
            }
        }
    } catch {
        Write-Log "Could not look for other copies: $($_.Exception.Message)"
    }
    $old = Get-RunningCopy
    if ($old -and $old.Id -ne $PID -and $ended -notcontains $old.Id) {
        Stop-Process -Id $old.Id -Force -ErrorAction SilentlyContinue
        $ended += $old.Id
    }
    if ($ended.Count) { Write-Log ('Ended the copy that was already running (process {0}).' -f ($ended -join ', ')) }
}

# ---------------------------------------------------------------- watch the clock
Stop-OtherCopies
Set-Content -LiteralPath $PidPath -Value $PID   # any copy that survived sees this and exits within 5 seconds
if (-not $NoTimer) { Open-Timer }
Import-TaskAlerts
Write-Log ('Started {0}. Data folder {1}. Watching {2} and the saved list, alerting {3} min before each start unless the list says otherwise.' -f $ScriptVersion, $DataFolder, $CsvPath, $LeadMinutes)
$startedAt = Get-Date
$lastWindowCheck = [datetime]::MinValue
$windowMisses = 0

$fired = @{}
$meetings = @()
$stamp = $null
$lastCheck = [datetime]::MinValue
while ($true) {
    try {
        # -Stop removes the pid file; a newer copy rewrites it. Either way, this copy steps aside (within 2 seconds).
        $owner = Get-Content -LiteralPath $PidPath -ErrorAction SilentlyContinue | Select-Object -First 1
        if ("$owner" -ne "$PID") { Write-Log 'Exiting.'; break }

        $h = Read-Handoff
        if ($h -and $h.Id -ne $script:LastHandoff) {
            $script:LastHandoff = $h.Id
            if ($h.Kind -eq 'tasks') {
                Save-TaskHandoff $h
            } else {
                Save-Handoff $h
                $lastCheck = [datetime]::MinValue    # load the new list right away
            }
        }

        $now = Get-Date

        # Close the timer window and the alerts stop too: after a 90-second start-up allowance,
        # check every 10 seconds and exit when the window has been missing three times in a row.
        if (-not $NoTimer -and ($now - $startedAt).TotalSeconds -ge 90 -and ($now - $lastWindowCheck).TotalSeconds -ge 10) {
            $lastWindowCheck = $now
            if (Test-TimerWindow) { $windowMisses = 0 } else { $windowMisses++ }
            if ($windowMisses -ge 3) {
                Write-Log 'The timer window was closed, so the pop-up alerts stopped too.'
                Remove-Item -LiteralPath $PidPath -Force -ErrorAction SilentlyContinue
                break
            }
        }

        if (($now - $lastCheck).TotalSeconds -ge 15) {
            $lastCheck = $now
            $src = Get-Source
            $sig = ''
            if ($src) { $sig = '{0}|{1:o}' -f $src.Path, $src.Stamp }
            if ($sig -ne $stamp) {
                $stamp = $sig
                if ($src) {
                    $meetings = @(Get-Meetings $src.Path)
                    Write-Log ('Loaded {0} upcoming meeting(s) from {1}' -f $meetings.Count, $src.Path)
                } else {
                    $meetings = @()
                    Write-Log 'No meetings.csv or saved list found yet.'
                }
            }
        }

        foreach ($m in $meetings) {
            if ($fired.ContainsKey($m.Key) -or $now -lt $m.Alert) { continue }
            $fired[$m.Key] = $true
            if ($now -le $m.Start.AddMinutes($GraceMinutes)) {
                Write-Log ('Alert: {0} at {1:h:mm tt}' -f $m.Name, $m.Start)
                Send-Alert (Format-AlertText $m $now)
            }
        }

        Invoke-TaskAlerts $now
    } catch {
        Write-Log "Error: $($_.Exception.Message)"
    }
    Start-Sleep -Seconds 2
}
