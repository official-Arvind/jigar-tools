#Requires -Version 5.1
# ================================================================
#  JIGAR TOOLS v2.1.0 - ABSOLUTE VELOCITY (THE TITAN ENGINE)
#  - 20x Parallel Titan Engine with RunspacePool
#  - Interactive EXCLUDE Sub-Menu (TreeView GUI with lazy loading)
#  - Granular folder/subfolder/file exclusion at runtime
#  - Most-specific-ancestor filter logic for partial selections
#  - In-Place Delta-Sync (DeviceName Folder)
#  - Location Memory (settings.json)
#  - Persistent Logging (Logs\ folder + Backup_Log.html)
#  - Graceful Ctrl+C Cancellation with ADB Temp Cleanup
#  - 3-Stage Fallback: Unconditionally defeats all ADB path bugs
#  - Smart Routing: Bypasses Virtual Drive for Root files
#  - APatch/Magisk/KernelSU Global Mount: Resolves /data/media/0
# ================================================================
param(
    [switch]$NonInteractive
)

# ================================================================
#  SHARED HELPERS (quoting, ADB runner, path sanitizer, formatting)
# ================================================================
function ConvertTo-JgrWinArg {
    # Quotes a single argument per Windows CommandLineToArgvW rules.
    param([AllowEmptyString()][string]$Arg)
    if ($null -eq $Arg -or $Arg.Length -eq 0) { return '""' }
    if ($Arg -notmatch '[\s"]') { return $Arg }
    $sb = [System.Text.StringBuilder]::new()
    [void]$sb.Append('"')
    $bs = 0
    foreach ($ch in $Arg.ToCharArray()) {
        if ($ch -eq '\') {
            $bs++
        } elseif ($ch -eq '"') {
            if ($bs -gt 0) { [void]$sb.Append('\', $bs * 2) }
            $bs = 0
            [void]$sb.Append('\"')
        } else {
            if ($bs -gt 0) { [void]$sb.Append('\', $bs) }
            $bs = 0
            [void]$sb.Append($ch)
        }
    }
    if ($bs -gt 0) { [void]$sb.Append('\', $bs * 2) }
    [void]$sb.Append('"')
    return $sb.ToString()
}

function ConvertTo-JgrPosixSingleQuoted {
    # Wraps a string in POSIX single quotes so sh treats every char literally.
    param([AllowEmptyString()][string]$Value)
    return "'" + ($Value -replace "'", "'\''") + "'"
}

function Invoke-JgrAdb {
    param(
        [string]$AdbExe,
        [string[]]$Arguments,
        [switch]$CaptureOutput
    )
    $pInfo = New-Object System.Diagnostics.ProcessStartInfo
    $pInfo.FileName = $AdbExe
    $pInfo.Arguments = ($Arguments | ForEach-Object { ConvertTo-JgrWinArg $_ }) -join ' '
    $pInfo.UseShellExecute = $false
    $pInfo.CreateNoWindow = $true
    if ($CaptureOutput) {
        $pInfo.RedirectStandardOutput = $true
        $pInfo.RedirectStandardError  = $true
        $pInfo.StandardOutputEncoding = [System.Text.Encoding]::UTF8
        $pInfo.StandardErrorEncoding  = [System.Text.Encoding]::UTF8
    }
    $proc = $null
    try {
        $proc = [System.Diagnostics.Process]::Start($pInfo)
        if ($null -eq $proc) {
            return [PSCustomObject]@{ ExitCode = -1; StdOut = ''; StdErr = 'Failed to start process' }
        }
        $stdOut = ''
        $stdErr = ''
        if ($CaptureOutput) {
            # Read stderr asynchronously to prevent pipe deadlocks on large output.
            $errTask = $proc.StandardError.ReadToEndAsync()
            $stdOut  = $proc.StandardOutput.ReadToEnd()
            $stdErr  = $errTask.GetAwaiter().GetResult()
        }
        $proc.WaitForExit()
        return [PSCustomObject]@{ ExitCode = $proc.ExitCode; StdOut = $stdOut; StdErr = $stdErr }
    } catch {
        return [PSCustomObject]@{ ExitCode = -1; StdOut = ''; StdErr = $_.Exception.Message }
    } finally {
        if ($null -ne $proc) { $proc.Dispose() }
    }
}

function Format-JgrSize {
    param([long]$Bytes)
    if ($Bytes -ge 1TB) { return "{0:N2} TB" -f ($Bytes / 1TB) }
    if ($Bytes -ge 1GB) { return "{0:N2} GB" -f ($Bytes / 1GB) }
    if ($Bytes -ge 1MB) { return "{0:N2} MB" -f ($Bytes / 1MB) }
    if ($Bytes -ge 1KB) { return "{0:N2} KB" -f ($Bytes / 1KB) }
    return "$Bytes Bytes"
}

function ConvertTo-JgrWindowsRelPath {
    # Normalizes an Android relative path (./dir/file or dir/file) to a safe Windows relative path.
    param([string]$RelPath)
    $clean = $RelPath
    if ($clean.StartsWith('./')) { $clean = $clean.Substring(2) }
    $reserved = @('CON','PRN','AUX','NUL','COM1','COM2','COM3','COM4','COM5','COM6','COM7','COM8','COM9','LPT1','LPT2','LPT3','LPT4','LPT5','LPT6','LPT7','LPT8','LPT9')
    $segments = foreach ($seg in $clean.Split('/')) {
        $s = $seg -replace '[<>:"|?*\x00-\x1F]', '_'
        $s = $s.TrimEnd('. ')
        if ($s -eq '') { $s = '_' }
        $dotIdx = $s.IndexOf('.')
        $baseName = if ($dotIdx -gt 0) { $s.Substring(0, $dotIdx) } else { $s }
        if ($reserved -contains $baseName.ToUpperInvariant()) {
            $s = '_' + $s
        }
        $s
    }
    return ($segments -join '/')
}

function Get-JgrSubstMappings {
    $map = @{}
    $substOut = & subst 2>$null
    if ($substOut) {
        foreach ($line in $substOut) {
            if ($line -match '^([A-Z]:)\\?: => (.*)$') {
                $map[$Matches[1].ToUpperInvariant()] = $Matches[2].Trim()
            }
        }
    }
    return $map
}

function Remove-JgrSubstDrive {
    param([string]$Drive, [int]$Retries = 5, [int]$DelayMs = 150)
    $drvKey = $Drive.TrimEnd('\').ToUpperInvariant()
    for ($i = 0; $i -lt $Retries; $i++) {
        & subst $drvKey /D 2>$null | Out-Null
        $mappings = Get-JgrSubstMappings
        if (-not $mappings.ContainsKey($drvKey)) { return $true }
        Start-Sleep -Milliseconds $DelayMs
    }
    return $false
}

function Resolve-JgrAdbExe {
    param([string]$ScriptRoot)
    $toolDir = Join-Path $ScriptRoot 'bin'
    $localAdb = Join-Path $toolDir 'adb.exe'
    if (Test-Path $localAdb) { return $localAdb }

    $sysAdb = Get-Command adb -ErrorAction SilentlyContinue
    if ($sysAdb -and $sysAdb.Source -and (Test-Path $sysAdb.Source)) {
        return $sysAdb.Source
    }

    if (-not (Test-Path $toolDir)) { New-Item -ItemType Directory -Force -Path $toolDir | Out-Null }
    Write-Host "`n[SYSTEM] Downloading Official ADB Platform-Tools..." -ForegroundColor Yellow
    $url     = 'https://dl.google.com/android/repository/platform-tools-latest-windows.zip'
    $zipPath = Join-Path $toolDir 'tools.zip'
    try {
        [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12
        Invoke-WebRequest -Uri $url -OutFile $zipPath -UseBasicParsing -ErrorAction Stop
        Expand-Archive -Path $zipPath -DestinationPath $toolDir -Force -ErrorAction Stop
        $extracted = Join-Path $toolDir 'platform-tools'
        if (Test-Path $extracted) {
            Move-Item -Path (Join-Path $extracted '*') -Destination $toolDir -Force -ErrorAction Stop
            Remove-Item -Path $extracted -Recurse -Force -ErrorAction SilentlyContinue
        }
        Remove-Item -Path $zipPath -Force -ErrorAction SilentlyContinue
    } catch {
        Remove-Item -Path $zipPath -Force -ErrorAction SilentlyContinue
        throw "Failed to download ADB platform-tools: $($_.Exception.Message)"
    }
    if (-not (Test-Path $localAdb)) {
        throw 'ADB download completed but adb.exe was not found in bin\.'
    }
    return $localAdb
}

function Write-JgrUtf8NoBom {
    param([string]$Path, [string]$Content)
    [System.IO.File]::WriteAllText($Path, $Content, [System.Text.UTF8Encoding]::new($false))
}

function Invoke-JgrAndroidScan {
    param(
        [string]$AdbExe,
        [string]$Serial,
        [string]$TargetDir,
        [bool]$UseSu
    )
    $qTarget = ConvertTo-JgrPosixSingleQuoted $TargetDir
    $cmdPrimary  = "find $qTarget -type f -print0 2>/dev/null | xargs -0 stat -c '%s|%n' 2>/dev/null"
    $cmdFallback = "find $qTarget -type f -exec stat -c '%s|%n' {} + 2>/dev/null"

    $candidates = @($cmdPrimary, $cmdFallback)
    foreach ($cmd in $candidates) {
        $shellCmd = if ($UseSu) { 'su -c ' + (ConvertTo-JgrPosixSingleQuoted $cmd) } else { $cmd }
        $res = Invoke-JgrAdb -AdbExe $AdbExe -Arguments @('-s', $Serial, 'shell', $shellCmd) -CaptureOutput
        if ($res.StdOut -and $res.StdOut.Trim().Length -gt 0) {
            $map = @{}
            $lines = $res.StdOut -split "`n"
            foreach ($rawLine in $lines) {
                $line = $rawLine.TrimEnd("`r")
                $idx  = $line.IndexOf('|')
                if ($idx -gt 0) {
                    [long]$sz = 0
                    if (-not [long]::TryParse($line.Substring(0, $idx), [ref]$sz)) { continue }
                    $raw = $line.Substring($idx + 1)
                    if ($raw.StartsWith($TargetDir + '/')) {
                        $raw = './' + $raw.Substring($TargetDir.Length + 1)
                    } elseif ($raw.StartsWith($TargetDir)) {
                        $raw = './' + $raw.Substring($TargetDir.Length).TrimStart('/')
                    }
                    # Strip spurious storage/emulated/0 nesting (FUSE namespace artifact)
                    if ($raw.StartsWith('./storage/emulated/0/')) {
                        $raw = './' + $raw.Substring('./storage/emulated/0/'.Length)
                    }
                    if ($raw.StartsWith('./') -and $raw.Length -gt 2) {
                        $map[$raw] = $sz
                    }
                }
            }
            if ($map.Count -gt 0) { return $map }
        }
    }
    return @{}
}

# ================================================================
#  INTERACTIVE SELECTION ENGINE  (shared helper functions)
#  - Build-JgrPathIndex    : flat path list  -> nested dictionary
#  - Add-JgrTreeChildren   : lazy-populate a TreeView node
#  - Set-JgrCheckedDeep    : propagate checked state to children
#  - Get-JgrNodeStates     : harvest path->bool map from live tree
#  - Show-JigarExcludeMenu : full WinForms GUI (EXCLUDE mode)
#  - Test-JgrExcluded      : most-specific-ancestor lookup
# ================================================================
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
$OutputEncoding = [System.Text.Encoding]::UTF8
Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$script:JgrPlaceholder    = '__JGR_PH__'
$script:SuppressTreeCheck = $false

function Build-JgrPathIndex {
    param([string[]] $Paths)
    $idx = [System.Collections.Generic.Dictionary[string,
        [System.Collections.Generic.SortedSet[string]]]]::new(
        [System.StringComparer]::OrdinalIgnoreCase)
    if (-not $Paths) { return $idx }
    foreach ($p in $Paths) {
        if ([string]::IsNullOrEmpty($p)) { continue }
        $rel   = $p -replace '^\.\./', '' -replace '^\./', ''
        $parts = $rel.Split('/')
        for ($d = 0; $d -lt $parts.Count; $d++) {
            $pk = if ($d -eq 0) { '' } else { ($parts[0..($d-1)]) -join '/' }
            if (-not $idx.ContainsKey($pk)) {
                $idx[$pk] = [System.Collections.Generic.SortedSet[string]]::new(
                    [System.StringComparer]::OrdinalIgnoreCase)
            }
            [void]$idx[$pk].Add($parts[$d])
        }
    }
    return $idx
}

function Add-JgrTreeChildren {
    param(
        [System.Windows.Forms.TreeNode] $Parent,
        [object]  $Index,
        [string]  $ParentPath,
        [bool]    $Checked,
        [System.Drawing.Font] $BoldFont
    )
    $Parent.Nodes.Clear()
    if (-not $Index.ContainsKey($ParentPath)) { return }
    foreach ($child in $Index[$ParentPath]) {
        $childPath  = if ($ParentPath -eq '') { $child } else { "$ParentPath/$child" }
        $tn         = [System.Windows.Forms.TreeNode]::new($child)
        $tn.Tag     = $childPath
        $tn.Checked = $Checked
        $isFolder   = $Index.ContainsKey($childPath)
        if ($isFolder) {
            if ($null -ne $BoldFont) { $tn.NodeFont = $BoldFont }
            [void]$tn.Nodes.Add([System.Windows.Forms.TreeNode]::new($script:JgrPlaceholder))
        } else {
            $tn.ForeColor = [System.Drawing.Color]::FromArgb(160, 200, 255)
        }
        [void]$Parent.Nodes.Add($tn)
    }
}

function Set-JgrCheckedDeep {
    param([System.Windows.Forms.TreeNode] $Node, [bool] $State)
    $Node.Checked = $State
    foreach ($child in $Node.Nodes) {
        if ($child.Text -ne $script:JgrPlaceholder) {
            Set-JgrCheckedDeep -Node $child -State $State
        }
    }
}

function Get-JgrNodeStates {
    param(
        [System.Windows.Forms.TreeNodeCollection] $Nodes,
        [hashtable] $States
    )
    foreach ($n in $Nodes) {
        if ($n.Text -eq $script:JgrPlaceholder) { continue }
        $States[$n.Tag.ToString()] = $n.Checked
        Get-JgrNodeStates -Nodes $n.Nodes -States $States
    }
}

function Test-JgrExcluded {
    # Returns $true if the file should be EXCLUDED (most-specific ancestor wins)
    param([string] $RelPath, [hashtable] $NodeStates)
    $path  = $RelPath -replace '^\./', ''
    $parts = $path.Split('/')
    $best  = $false   # default: NOT excluded
    for ($d = 1; $d -le $parts.Count; $d++) {
        $ancestor = ($parts[0..($d-1)]) -join '/'
        if ($NodeStates.ContainsKey($ancestor)) { $best = [bool]$NodeStates[$ancestor] }
    }
    return $best
}

function Show-JigarExcludeMenu {
    param(
        [string]   $FormTitle,
        [string[]] $FilePaths,
        [string]   $IconPath = ''
    )

    $pathIndex = Build-JgrPathIndex -Paths $FilePaths
    $boldFont  = [System.Drawing.Font]::new('Segoe UI', 9, [System.Drawing.FontStyle]::Bold)

    # -- Form ------------------------------------------------------
    $form = [System.Windows.Forms.Form]::new()
    $form.Text          = $FormTitle
    $form.Size          = [System.Drawing.Size]::new(780, 560)
    $form.MinimumSize   = [System.Drawing.Size]::new(720, 520)
    $form.StartPosition = 'CenterScreen'
    $form.BackColor     = [System.Drawing.Color]::FromArgb(18, 18, 28)
    $form.ForeColor     = [System.Drawing.Color]::FromArgb(220, 220, 240)
    if ($IconPath -and (Test-Path $IconPath)) {
        try { $form.Icon = [System.Drawing.Icon]::new($IconPath) } catch {}
    }

    # -- Top instruction banner -------------------------------------
    $pnlTop = [System.Windows.Forms.Panel]::new()
    $pnlTop.Dock      = 'Top'
    $pnlTop.Height    = 62
    $pnlTop.BackColor = [System.Drawing.Color]::FromArgb(28, 14, 14)
    $pnlTop.Padding   = [System.Windows.Forms.Padding]::new(12, 8, 12, 4)

    $lblTitle = [System.Windows.Forms.Label]::new()
    $lblTitle.Text      = '[EXCLUDE] SELECT FOLDERS / FILES TO EXCLUDE FROM BACKUP'
    $lblTitle.ForeColor = [System.Drawing.Color]::FromArgb(255, 90, 90)
    $lblTitle.Font      = [System.Drawing.Font]::new('Segoe UI', 10, [System.Drawing.FontStyle]::Bold)
    $lblTitle.Dock      = 'Top'
    $lblTitle.Height    = 26

    $lblSub = [System.Windows.Forms.Label]::new()
    $lblSub.Text      = '  Checked items will be SKIPPED. Uncheck a child to rescue it. Press ENTER to Confirm.'
    $lblSub.ForeColor = [System.Drawing.Color]::FromArgb(180, 120, 120)
    $lblSub.Font      = [System.Drawing.Font]::new('Segoe UI', 8)
    $lblSub.Dock      = 'Top'
    $lblSub.Height    = 20

    $pnlTop.Controls.Add($lblSub)
    $pnlTop.Controls.Add($lblTitle)

    # -- Status strip ---------------------------------------------
    $status = [System.Windows.Forms.ToolStripStatusLabel]::new()
    $status.Text      = '0 item(s) marked for exclusion'
    $status.ForeColor = [System.Drawing.Color]::FromArgb(200, 160, 100)
    $statusBar = [System.Windows.Forms.StatusStrip]::new()
    $statusBar.BackColor = [System.Drawing.Color]::FromArgb(12, 12, 20)
    [void]$statusBar.Items.Add($status)

    # -- TreeView -------------------------------------------------
    $tv = [System.Windows.Forms.TreeView]::new()
    $tv.CheckBoxes  = $true
    $tv.Dock        = 'Fill'
    $tv.Font        = [System.Drawing.Font]::new('Segoe UI', 9)
    $tv.BackColor   = [System.Drawing.Color]::FromArgb(22, 22, 34)
    $tv.ForeColor   = [System.Drawing.Color]::FromArgb(210, 210, 235)
    $tv.BorderStyle = 'None'
    $tv.Scrollable  = $true

    # -- Bottom panel ---------------------------------------------
    $pnlBot = [System.Windows.Forms.Panel]::new()
    $pnlBot.Dock      = 'Bottom'
    $pnlBot.Height    = 54
    $pnlBot.BackColor = [System.Drawing.Color]::FromArgb(14, 14, 22)

    $mkBtn = {
        param([string]$T, [int]$X, [string]$BG6)
        $b = [System.Windows.Forms.Button]::new()
        $b.Text      = $T
        $b.Size      = [System.Drawing.Size]::new(96, 34)
        $b.Location  = [System.Drawing.Point]::new($X, 10)
        $b.FlatStyle = 'Flat'
        $b.BackColor = [System.Drawing.ColorTranslator]::FromHtml($BG6)
        $b.ForeColor = [System.Drawing.Color]::White
        $b.Font      = [System.Drawing.Font]::new('Segoe UI', 8)
        $b.FlatAppearance.BorderSize = 0
        return $b
    }

    $btnAll      = & $mkBtn 'Check All'  10  '#1a5c2e'
    $btnNone     = & $mkBtn 'Clear All'  112 '#5c1a1a'
    $btnExpand   = & $mkBtn 'Expand All' 214 '#1a2d5c'
    $btnCollapse = & $mkBtn 'Collapse'   316 '#2e2e40'

    $btnProceed = [System.Windows.Forms.Button]::new()
    $btnProceed.Text      = 'Confirm [ENTER]'
    $btnProceed.Size      = [System.Drawing.Size]::new(132, 34)
    $btnProceed.FlatStyle = 'Flat'
    $btnProceed.BackColor = [System.Drawing.Color]::FromArgb(0, 100, 200)
    $btnProceed.ForeColor = [System.Drawing.Color]::White
    $btnProceed.Font      = [System.Drawing.Font]::new('Segoe UI', 9, [System.Drawing.FontStyle]::Bold)
    $btnProceed.FlatAppearance.BorderSize = 0
    $btnProceed.Anchor       = 'Top, Right'
    $btnProceed.DialogResult = 'OK'

    $btnSkip = [System.Windows.Forms.Button]::new()
    $btnSkip.Text      = 'Skip (Backup All)'
    $btnSkip.Size      = [System.Drawing.Size]::new(132, 34)
    $btnSkip.FlatStyle = 'Flat'
    $btnSkip.BackColor = [System.Drawing.Color]::FromArgb(50, 50, 65)
    $btnSkip.ForeColor = [System.Drawing.Color]::White
    $btnSkip.Font      = [System.Drawing.Font]::new('Segoe UI', 9)
    $btnSkip.FlatAppearance.BorderSize = 0
    $btnSkip.Anchor       = 'Top, Right'
    $btnSkip.DialogResult = 'Cancel'

    $layoutRightButtons = {
        $w = $pnlBot.ClientSize.Width
        $btnProceed.Location = [System.Drawing.Point]::new(($w - $btnProceed.Width - 10), 10)
        $btnSkip.Location    = [System.Drawing.Point]::new(($btnProceed.Left - $btnSkip.Width - 8), 10)
    }
    $pnlBot.add_Resize($layoutRightButtons)
    $form.add_Shown($layoutRightButtons)

    $pnlBot.Controls.AddRange(@($btnAll, $btnNone, $btnExpand, $btnCollapse, $btnProceed, $btnSkip))
    $form.AcceptButton = $btnProceed
    $form.CancelButton = $btnSkip

    # -- Populate root nodes ---------------------------------------
    $tv.BeginUpdate()
    if ($pathIndex.ContainsKey('')) {
        foreach ($child in $pathIndex['']) {
            $tn         = [System.Windows.Forms.TreeNode]::new($child)
            $tn.Tag     = $child
            $tn.Checked = $false
            $isFolder   = $pathIndex.ContainsKey($child)
            if ($isFolder) {
                $tn.NodeFont = $boldFont
                [void]$tn.Nodes.Add([System.Windows.Forms.TreeNode]::new($script:JgrPlaceholder))
            } else {
                $tn.ForeColor = [System.Drawing.Color]::FromArgb(160, 200, 255)
            }
            [void]$tv.Nodes.Add($tn)
        }
    }
    $tv.EndUpdate()

    # -- Helper: refresh status bar count -------------------------
    $updateStatus = {
        $st = @{}
        Get-JgrNodeStates -Nodes $tv.Nodes -States $st
        $c = @($st.Values | Where-Object { $_ -eq $true }).Count
        $status.Text = "$c item(s) marked for exclusion"
    }

    # -- Events ----------------------------------------------------
    $tv.add_BeforeExpand({
        param($s, $e)
        $node = $e.Node
        if ($node.Nodes.Count -eq 1 -and $node.Nodes[0].Text -eq $script:JgrPlaceholder) {
            $s.BeginUpdate()
            Add-JgrTreeChildren -Parent $node -Index $pathIndex -ParentPath $node.Tag.ToString() -Checked $node.Checked -BoldFont $boldFont
            $s.EndUpdate()
        }
    })

    $tv.add_AfterCheck({
        param($s, $e)
        if ($script:SuppressTreeCheck) { return }
        $script:SuppressTreeCheck = $true
        Set-JgrCheckedDeep -Node $e.Node -State $e.Node.Checked
        $script:SuppressTreeCheck = $false
        & $updateStatus
    })

    $btnAll.add_Click({
        $script:SuppressTreeCheck = $true
        $tv.BeginUpdate()
        foreach ($n in $tv.Nodes) { Set-JgrCheckedDeep -Node $n -State $true }
        $tv.EndUpdate()
        $script:SuppressTreeCheck = $false
        & $updateStatus
    })

    $btnNone.add_Click({
        $script:SuppressTreeCheck = $true
        $tv.BeginUpdate()
        foreach ($n in $tv.Nodes) { Set-JgrCheckedDeep -Node $n -State $false }
        $tv.EndUpdate()
        $script:SuppressTreeCheck = $false
        & $updateStatus
    })

    $btnExpand.add_Click({
        $tv.BeginUpdate()
        $tv.ExpandAll()
        $tv.EndUpdate()
    })
    $btnCollapse.add_Click({
        $tv.BeginUpdate()
        $tv.CollapseAll()
        $tv.EndUpdate()
    })

    $form.Controls.Add($tv)
    $form.Controls.Add($pnlTop)
    $form.Controls.Add($pnlBot)
    $form.Controls.Add($statusBar)
    & $layoutRightButtons

    $dlgResult = $form.ShowDialog()
    $nodeStates = @{}
    if ($dlgResult -eq 'OK') {
        Get-JgrNodeStates -Nodes $tv.Nodes -States $nodeStates
    }
    if ($null -ne $form.Icon) { $form.Icon.Dispose() }
    $form.Dispose()
    $boldFont.Dispose()
    if ($dlgResult -ne 'OK') { return $null }  # null = skip filter
    return $nodeStates
}

# ================================================================
#  HTML BACKUP LOG GENERATION HELPERS
# ================================================================
function Update-JigarHtmlLog {
    param(
        [string] $BaseDir,
        [string] $Device,
        [object] $SyncedFiles,
        [bool]   $IsAbort
    )

    if ([string]::IsNullOrWhiteSpace($BaseDir)) { return }
    $LogHtml = Join-Path $BaseDir 'Backup_Log.html'

    # Cap embedded file list per session to keep HTML responsive on massive backups
    $maxLoggedFiles = 5000
    $filesJsonList = [System.Collections.Generic.List[object]]::new()
    [long]$totalBytes = 0
    $fileIdx = 0
    $filesCount = 0
    foreach ($f in $SyncedFiles) {
        $filesCount++
        [long]$fSize = 0
        if ($null -ne $f.size) { $fSize = [long]$f.size }
        $totalBytes += $fSize
        if ($fileIdx -lt $maxLoggedFiles) {
            $filesJsonList.Add(@{
                name = [string]$f.name
                size = Format-JgrSize -Bytes $fSize
            })
        }
        $fileIdx++
    }
    if ($filesCount -gt $maxLoggedFiles) {
        $omitted = $filesCount - $maxLoggedFiles
        $filesJsonList.Add(@{
            name = "... and $omitted more file(s) omitted (see Logs\SyncLog_*.txt for full details)"
            size = '-'
        })
    }

    $statusStr = if ($IsAbort) { 'Aborted' } else { 'Success' }
    $newEntry = @{
        device     = $Device
        timestamp  = (Get-Date -Format 'yyyy-MM-dd HH:mm:ss')
        filesCount = $filesCount
        totalSize  = Format-JgrSize -Bytes $totalBytes
        status     = $statusStr
        filesList  = $filesJsonList.ToArray()
    }

    $htmlContent = $null
    if (Test-Path $LogHtml) {
        try { $htmlContent = [System.IO.File]::ReadAllText($LogHtml, [System.Text.Encoding]::UTF8) } catch {}
    }

    $history = [System.Collections.ArrayList]::new()
    if ($htmlContent -and $htmlContent -match '(?s)/\* JGR_DATA_START \*/const SYNC_HISTORY = (.*);/\* JGR_DATA_END \*/') {
        try {
            $parsed = ConvertFrom-Json $Matches[1]
            if ($null -ne $parsed) {
                foreach ($item in @($parsed)) {
                    [void]$history.Add($item)
                }
            }
        } catch {}
    }

    [void]$history.Insert(0, $newEntry)
    if ($history.Count -gt 50) {
        $trimmed = [System.Collections.ArrayList]::new()
        for ($i = 0; $i -lt 50; $i++) { [void]$trimmed.Add($history[$i]) }
        $history = $trimmed
    }

    $newJson = ConvertTo-Json -InputObject $history.ToArray() -Depth 5 -Compress
    # Prevent </script> inside filenames from breaking the HTML script tag
    $newJson = $newJson -replace '</', '<\/'

    $template    = Get-JigarHtmlTemplate
    $target      = '/* JGR_DATA_START */const SYNC_HISTORY = [];/* JGR_DATA_END */'
    $replacement = "/* JGR_DATA_START */const SYNC_HISTORY = $newJson;/* JGR_DATA_END */"
    $updatedHtml = $template.Replace($target, $replacement)

    Write-JgrUtf8NoBom -Path $LogHtml -Content $updatedHtml
}

function Get-JigarHtmlTemplate {
    return @'
<!DOCTYPE html>
<html lang="en">
<head>
    <meta charset="UTF-8">
    <meta name="viewport" content="width=device-width, initial-scale=1.0">
    <title>Jigar Tools &#8212; Sync Control Center</title>
    <link href="https://fonts.googleapis.com/css2?family=Inter:wght@300;400;500;600;700&display=swap" rel="stylesheet">
    <style>
        :root {
            --bg-color: #0b0f19;
            --card-bg: #151d30;
            --accent-color: #7b61ff;
            --accent-success: #00e676;
            --accent-warning: #ffb300;
            --accent-danger: #ff1744;
            --text-main: #f3f4f6;
            --text-secondary: #9ca3af;
            --border-color: #24324f;
        }
        * { box-sizing: border-box; margin: 0; padding: 0; }
        body { font-family: 'Inter', system-ui, sans-serif; background-color: var(--bg-color); color: var(--text-main); line-height: 1.6; padding: 2rem; }
        .container { max-width: 1200px; margin: 0 auto; }
        header { display: flex; justify-content: space-between; align-items: center; margin-bottom: 2rem; border-bottom: 1px solid var(--border-color); padding-bottom: 1.5rem; gap: 1rem; flex-wrap: wrap; }
        .brand h1 { font-size: 2.25rem; font-weight: 700; background: linear-gradient(135deg, #7b61ff 0%, #00e5ff 100%); -webkit-background-clip: text; background-clip: text; -webkit-text-fill-color: transparent; }
        .brand p { color: var(--text-secondary); font-size: 0.875rem; margin-top: 0.25rem; }
        .badge-live { background-color: rgba(123, 97, 255, 0.1); color: var(--accent-color); border: 1px solid var(--accent-color); padding: 0.25rem 0.75rem; border-radius: 9999px; font-size: 0.75rem; font-weight: 600; text-transform: uppercase; letter-spacing: 0.05em; }
        .stats-grid { display: grid; grid-template-columns: repeat(auto-fit, minmax(260px, 1fr)); gap: 1.5rem; margin-bottom: 2.5rem; }
        .stat-card { background-color: var(--card-bg); border: 1px solid var(--border-color); border-radius: 12px; padding: 1.5rem; transition: border-color 0.2s ease, transform 0.2s ease; box-shadow: 0 4px 6px -1px rgba(0,0,0,0.1); }
        .stat-card:hover { transform: translateY(-2px); border-color: var(--accent-color); }
        .stat-card h3 { color: var(--text-secondary); font-size: 0.875rem; font-weight: 500; text-transform: uppercase; letter-spacing: 0.05em; margin-bottom: 0.5rem; }
        .stat-card .value { font-size: 1.75rem; font-weight: 700; color: var(--text-main); }
        .stat-card .desc { font-size: 0.75rem; color: var(--text-secondary); margin-top: 0.25rem; word-break: break-word; }
        .history-section { background-color: var(--card-bg); border: 1px solid var(--border-color); border-radius: 16px; padding: 2rem; box-shadow: 0 4px 6px -1px rgba(0,0,0,0.1); overflow-x: auto; }
        .section-header { display: flex; justify-content: space-between; align-items: center; margin-bottom: 1.5rem; }
        .section-header h2 { font-size: 1.25rem; font-weight: 600; }
        table { width: 100%; border-collapse: collapse; text-align: left; min-width: 640px; }
        th { color: var(--text-secondary); font-size: 0.875rem; font-weight: 500; padding: 1rem; border-bottom: 1px solid var(--border-color); }
        td { padding: 1rem; border-bottom: 1px solid var(--border-color); font-size: 0.875rem; }
        tr:hover td { background-color: rgba(255,255,255,0.02); }
        .status-badge { display: inline-flex; align-items: center; padding: 0.25rem 0.5rem; border-radius: 6px; font-size: 0.75rem; font-weight: 600; }
        .status-badge.success { background-color: rgba(0,230,118,0.1); color: var(--accent-success); }
        .status-badge.aborted { background-color: rgba(255,23,68,0.1); color: var(--accent-danger); }
        .btn-details { background: none; border: 1px solid var(--border-color); color: var(--text-main); padding: 0.375rem 0.75rem; border-radius: 6px; font-size: 0.75rem; cursor: pointer; transition: background-color 0.2s ease, border-color 0.2s ease; }
        .btn-details:hover { background-color: var(--accent-color); border-color: var(--accent-color); }
        .details-row { display: none; }
        .details-content { background-color: rgba(0,0,0,0.2); padding: 1.5rem; border-radius: 8px; margin: 0.5rem 0; border: 1px dashed var(--border-color); }
        .details-title { font-size: 0.875rem; font-weight: 600; margin-bottom: 0.75rem; color: var(--text-main); }
        .file-list { max-height: 300px; overflow-y: auto; font-family: 'Courier New', monospace; font-size: 0.75rem; color: var(--text-secondary); list-style: none; padding-right: 0.5rem; }
        .file-list li { display: flex; justify-content: space-between; gap: 1rem; padding: 0.3rem 0; border-bottom: 1px solid rgba(255,255,255,0.05); }
        .file-list li span:first-child { word-break: break-all; }
        .file-list li span:last-child { white-space: nowrap; flex-shrink: 0; }
        .file-list li:last-child { border-bottom: none; }
        .file-list::-webkit-scrollbar { width: 6px; }
        .file-list::-webkit-scrollbar-track { background: rgba(0,0,0,0.1); }
        .file-list::-webkit-scrollbar-thumb { background: rgba(255,255,255,0.1); border-radius: 3px; }
        .file-list::-webkit-scrollbar-thumb:hover { background: rgba(255,255,255,0.2); }
        .empty-state { text-align: center; padding: 3rem; color: var(--text-secondary); }
    </style>
</head>
<body>
    <div class="container">
        <header>
            <div class="brand">
                <h1>Jigar Tools</h1>
                <p>Universal Device Synchronization Ledger</p>
            </div>
            <div class="badge-live">Live Log</div>
        </header>

        <div class="stats-grid">
            <div class="stat-card">
                <h3>Devices Monitored</h3>
                <div class="value" id="devices-count">0</div>
                <div class="desc" id="devices-list">None registered</div>
            </div>
            <div class="stat-card">
                <h3>Total Sync Actions</h3>
                <div class="value" id="total-actions">0</div>
                <div class="desc">Active sync operations</div>
            </div>
            <div class="stat-card">
                <h3>Total Transferred</h3>
                <div class="value" id="total-transferred">0 Bytes</div>
                <div class="desc">Bandwidth optimized via Delta Sync</div>
            </div>
        </div>

        <div class="history-section">
            <div class="section-header">
                <h2>Activity Ledger</h2>
            </div>
            <div id="ledger-container">
                <table id="ledger-table">
                    <thead>
                        <tr>
                            <th>Timestamp</th>
                            <th>Device</th>
                            <th>Status</th>
                            <th>Files Synced</th>
                            <th>Payload Size</th>
                            <th>Details</th>
                        </tr>
                    </thead>
                    <tbody id="ledger-body"></tbody>
                </table>
            </div>
        </div>
    </div>

    <script>
        /* JGR_DATA_START */const SYNC_HISTORY = [];/* JGR_DATA_END */

        function escapeHtml(val) {
            return String(val == null ? '' : val)
                .replace(/&/g, '&amp;')
                .replace(/</g, '&lt;')
                .replace(/>/g, '&gt;')
                .replace(/"/g, '&quot;')
                .replace(/'/g, '&#39;');
        }

        function formatBytes(b) {
            if (!b || b <= 0) return '0 Bytes';
            const k = 1024, s = ['Bytes','KB','MB','GB','TB'];
            const i = Math.min(s.length - 1, Math.floor(Math.log(b) / Math.log(k)));
            return parseFloat((b / Math.pow(k, i)).toFixed(2)) + ' ' + s[i];
        }

        function parseSize(s) {
            if (!s) return 0;
            const p = String(s).trim().split(/\s+/);
            const v = parseFloat(p[0].replace(/,/g, ''));
            if (isNaN(v)) return 0;
            const u = p[1] ? p[1].toUpperCase() : '';
            if (u === 'TB') return v * 1099511627776;
            if (u === 'GB') return v * 1073741824;
            if (u === 'MB') return v * 1048576;
            if (u === 'KB') return v * 1024;
            return v;
        }

        function toggleDetails(index) {
            const row = document.getElementById('details-' + index);
            if (!row) return;
            row.style.display = row.style.display === 'table-row' ? 'none' : 'table-row';
        }

        document.addEventListener('DOMContentLoaded', function() {
            var body = document.getElementById('ledger-body');
            if (!SYNC_HISTORY || SYNC_HISTORY.length === 0) {
                document.getElementById('ledger-container').innerHTML = '<div class="empty-state">No synchronization events recorded yet. Perform a backup to initialize this ledger.</div>';
                return;
            }

            var uniqueDevices = new Set();
            var totalTransferredBytes = 0;

            SYNC_HISTORY.forEach(function(entry) {
                if (entry.device) uniqueDevices.add(entry.device);
                totalTransferredBytes += parseSize(entry.totalSize);
            });

            document.getElementById('devices-count').innerText = uniqueDevices.size;
            document.getElementById('devices-list').innerText = uniqueDevices.size ? Array.from(uniqueDevices).join(', ') : 'None registered';
            document.getElementById('total-actions').innerText = SYNC_HISTORY.length;
            document.getElementById('total-transferred').innerText = formatBytes(totalTransferredBytes);

            body.innerHTML = '';
            SYNC_HISTORY.forEach(function(entry, idx) {
                var badgeClass = entry.status && String(entry.status).toLowerCase() === 'success' ? 'success' : 'aborted';
                var tr = document.createElement('tr');
                tr.innerHTML =
                    '<td>' + escapeHtml(entry.timestamp || '-') + '</td>' +
                    '<td><strong>' + escapeHtml(entry.device || '-') + '</strong></td>' +
                    '<td><span class="status-badge ' + badgeClass + '">' + escapeHtml(entry.status || '-') + '</span></td>' +
                    '<td>' + escapeHtml(entry.filesCount || 0) + ' file(s)</td>' +
                    '<td>' + escapeHtml(entry.totalSize || '0 Bytes') + '</td>' +
                    '<td><button type="button" class="btn-details" onclick="toggleDetails(' + idx + ')">Inspect</button></td>';
                body.appendChild(tr);

                var detailTr = document.createElement('tr');
                detailTr.id = 'details-' + idx;
                detailTr.className = 'details-row';

                var fileListItems = '';
                if (entry.filesList && entry.filesList.length > 0) {
                    entry.filesList.forEach(function(f) {
                        fileListItems += '<li><span>' + escapeHtml(f.name) + '</span><span>' + escapeHtml(f.size) + '</span></li>';
                    });
                } else {
                    fileListItems = '<li><span>No files transferred (Already in sync)</span><span>-</span></li>';
                }

                detailTr.innerHTML =
                    '<td colspan="6">' +
                        '<div class="details-content">' +
                            '<div class="details-title">Transferred Files &amp; Folders Log</div>' +
                            '<ul class="file-list">' + fileListItems + '</ul>' +
                        '</div>' +
                    '</td>';
                body.appendChild(detailTr);
            });
        });
    </script>
</body>
</html>
'@
}

# ================================================================
#  MAIN EXECUTION
# ================================================================
if ($env:OS -eq 'Windows_NT') {
    & chcp 65001 | Out-Null
}
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8
[Console]::InputEncoding  = [System.Text.Encoding]::UTF8
$ProgressPreference = 'Continue'
try { $Host.UI.RawUI.WindowTitle = 'Jigar Tools v2.1.0 - Titan Sync Engine' } catch {}
$ErrorActionPreference = 'SilentlyContinue'
[System.Environment]::SetEnvironmentVariable('LC_ALL', 'C.UTF-8')

# ----------------------------------------------------------------
#  LOGGING INIT (must be near top so all output is captured)
# ----------------------------------------------------------------
$LogsDir = Join-Path $PSScriptRoot 'Logs'
if (-not (Test-Path $LogsDir)) { New-Item -ItemType Directory -Force -Path $LogsDir | Out-Null }
$LogTimestamp = Get-Date -Format 'yyyy-MM-dd_HH-mm-ss'
$LogFile = Join-Path $LogsDir "SyncLog_$LogTimestamp.txt"
Start-Transcript -Path $LogFile -Append | Out-Null

Write-Host "`n ==============================================================" -ForegroundColor Cyan
Write-Host "   JIGAR SMART SYNC v2.1.0  (20x THREADS + 3-STAGE TITAN FALLBACK)" -ForegroundColor Cyan
Write-Host " ==============================================================" -ForegroundColor Cyan
Write-Host "   Log: $LogFile" -ForegroundColor DarkGray

# ----------------------------------------------------------------
#  0. AUTO-CLEANUP ORPHANED VIRTUAL DRIVES
# ----------------------------------------------------------------
$SettingsFile = Join-Path $PSScriptRoot 'settings.json'
$savedBase = ''
if (Test-Path $SettingsFile) {
    try {
        $parsed = [System.IO.File]::ReadAllText($SettingsFile, [System.Text.Encoding]::UTF8) | ConvertFrom-Json
        if ($parsed.LastBackupLocation) { $savedBase = [string]$parsed.LastBackupLocation }
    } catch {}
}

$substMap = Get-JgrSubstMappings
$normBase = if ($savedBase) { $savedBase.Replace('/', '\').TrimEnd('\') } else { '' }
foreach ($drv in @($substMap.Keys)) {
    $normTarget = $substMap[$drv].Replace('/', '\').TrimEnd('\')
    $matchesBase = ($normBase -and $normTarget.StartsWith($normBase, [System.StringComparison]::OrdinalIgnoreCase))
    $matchesLegacy = ($normTarget -match 'Smart_Backup|_\d{4}-\d\d-\d\d_')
    if ($matchesBase -or $matchesLegacy) {
        [void](Remove-JgrSubstDrive -Drive $drv -Retries 3 -DelayMs 100)
    }
}

# ----------------------------------------------------------------
#  1. PROVISION ADB
# ----------------------------------------------------------------
try {
    $adbExe = Resolve-JgrAdbExe -ScriptRoot $PSScriptRoot
} catch {
    Write-Host "`n[ERROR] $($_.Exception.Message)" -ForegroundColor Red
    Stop-Transcript | Out-Null
    if (-not $NonInteractive) { [void](Read-Host 'Press Enter to exit...') }
    exit 1
}

[void](Invoke-JgrAdb -AdbExe $adbExe -Arguments @('start-server'))
[void](Invoke-JgrAdb -AdbExe $adbExe -Arguments @('root'))

$devices = @()
for ($try = 0; $try -lt 5; $try++) {
    Start-Sleep -Seconds 1
    $devRes = Invoke-JgrAdb -AdbExe $adbExe -Arguments @('devices') -CaptureOutput
    if ($devRes.StdOut) {
        $devices = @($devRes.StdOut -split "`n" | ForEach-Object { $_.TrimEnd("`r") } | Where-Object { $_ -match '\tdevice$' })
        if ($devices.Count -gt 0) { break }
    }
}

if ($devices.Count -eq 0) {
    Write-Host "`n[ERROR] No device found. Plug in phone and enable USB Debugging." -ForegroundColor Red
    Stop-Transcript | Out-Null
    if (-not $NonInteractive) { [void](Read-Host 'Press Enter to exit...') }
    exit 1
}
$serial = ($devices[0].Split("`t")[0]).Trim()
Write-Host '[SYSTEM] Device Connected & Verified!' -ForegroundColor Green

# ----------------------------------------------------------------
#  1.5. DETECT ROOT & BUSYBOX CAPABILITIES
# ----------------------------------------------------------------
Write-Host '[SYSTEM] Probing device capabilities...' -ForegroundColor Yellow

$isAdbRoot   = $false
$isSuRoot    = $false
$busyboxPath = $null

$idRes = Invoke-JgrAdb -AdbExe $adbExe -Arguments @('-s', $serial, 'shell', 'id') -CaptureOutput
if ($idRes.StdOut -match 'uid=0\(root\)') {
    $isAdbRoot = $true
    Write-Host '[SYSTEM] Root Status: Native ADB Root active' -ForegroundColor Green
} else {
    $suRes = Invoke-JgrAdb -AdbExe $adbExe -Arguments @('-s', $serial, 'shell', "su -c 'id'") -CaptureOutput
    if ($suRes.StdOut -match 'uid=0\(root\)') {
        $isSuRoot = $true
        Write-Host '[SYSTEM] Root Status: Root via su (APatch/Magisk/KernelSU) verified' -ForegroundColor Green
    } else {
        Write-Host '[SYSTEM] Root Status: Non-Rooted Device' -ForegroundColor Yellow
    }
}

$bbPaths = @(
    'busybox',
    '/data/adb/modules/busybox-ndk/system/xbin/busybox',
    '/data/adb/modules/busybox-ndk/system/bin/busybox',
    '/data/adb/magisk/busybox',
    '/system/xbin/busybox',
    '/system/bin/busybox',
    '/sbin/busybox',
    '/data/local/tmp/busybox'
)

foreach ($path in $bbPaths) {
    $qPath = ConvertTo-JgrPosixSingleQuoted $path
    $bbCmd = if ($isSuRoot -and -not $isAdbRoot) { 'su -c ' + (ConvertTo-JgrPosixSingleQuoted $path) } else { $qPath }
    $bbRes = Invoke-JgrAdb -AdbExe $adbExe -Arguments @('-s', $serial, 'shell', $bbCmd) -CaptureOutput
    if ($bbRes.StdOut -match 'BusyBox v[0-9.]+\S*') {
        $busyboxPath = $path
        $bbVersion = $Matches[0]
        Write-Host "[SYSTEM] BusyBox     : Found at '$busyboxPath' ($bbVersion)" -ForegroundColor Green
        break
    }
}
if (-not $busyboxPath) {
    Write-Host '[SYSTEM] BusyBox     : Not found (proceeding with toybox/toolbox)' -ForegroundColor Yellow
}

# ----------------------------------------------------------------
#  FEATURE 1+2: DEVICE NAME + DYNAMIC FOLDER + LOCATION MEMORY
# ----------------------------------------------------------------
$Settings = @{ LastBackupLocation = $savedBase }

$modelRes = Invoke-JgrAdb -AdbExe $adbExe -Arguments @('-s', $serial, 'shell', 'getprop ro.product.model') -CaptureOutput
$rawModel = (('' + $modelRes.StdOut) -replace '[\r\n]+', ' ').Trim()
$DeviceName = ($rawModel -replace '[<>:"/\\|?*\x00-\x1F]', '_' -replace '\s+', '_').Trim('_. ')
$reservedDev = @('CON','PRN','AUX','NUL','COM1','COM2','COM3','COM4','COM5','COM6','COM7','COM8','COM9','LPT1','LPT2','LPT3','LPT4','LPT5','LPT6','LPT7','LPT8','LPT9')
if ([string]::IsNullOrWhiteSpace($DeviceName) -or ($reservedDev -contains $DeviceName.ToUpperInvariant())) {
    $DeviceName = if ([string]::IsNullOrWhiteSpace($DeviceName)) { 'Android_Device' } else { '_' + $DeviceName }
}

Write-Host "[SYSTEM] Device Model : $rawModel" -ForegroundColor DarkCyan
Write-Host "[SYSTEM] Folder Name  : $DeviceName" -ForegroundColor DarkCyan

$baseBackupPath = $null
$savedPath = $Settings.LastBackupLocation

if ($savedPath -and (Test-Path $savedPath)) {
    Write-Host "`n[CONFIG] Previous backup location found:" -ForegroundColor Yellow
    Write-Host "         $savedPath" -ForegroundColor White
    if ($NonInteractive) {
        Write-Host '         [AUTO-SELECT] Non-interactive mode active, using saved path.' -ForegroundColor Green
        $baseBackupPath = $savedPath
    } else {
        $useOld = Read-Host '         Use this location? [Y/N]'
        if (('' + $useOld).Trim().ToUpperInvariant() -eq 'Y') {
            $baseBackupPath = $savedPath
        }
    }
}

if (-not $baseBackupPath) {
    Write-Host "`n[CONFIG] Select base backup location..." -ForegroundColor Yellow
    $fb = New-Object System.Windows.Forms.FolderBrowserDialog
    $fb.Description = 'Select Base Backup Folder (e.g. D:\Backups)'
    $fb.ShowNewFolderButton = $true
    if ($savedPath -and (Test-Path $savedPath)) { $fb.SelectedPath = $savedPath }
    $fbRes = $fb.ShowDialog()
    $selectedFolder = $fb.SelectedPath
    $fb.Dispose()
    if ($fbRes -ne 'OK' -or [string]::IsNullOrWhiteSpace($selectedFolder)) {
        Write-Host '[ABORT] No folder selected. Exiting.' -ForegroundColor Red
        Stop-Transcript | Out-Null
        exit 0
    }
    $baseBackupPath = $selectedFolder
    $Settings.LastBackupLocation = $baseBackupPath
    Write-JgrUtf8NoBom -Path $SettingsFile -Content ($Settings | ConvertTo-Json)
    Write-Host '[CONFIG] Saved new location to settings.json' -ForegroundColor DarkGray
}

# Build Destination Folder (Device Name only for in-place Sync)
$destPath = Join-Path $baseBackupPath $DeviceName
if (-not (Test-Path $destPath)) { New-Item -ItemType Directory -Path $destPath -Force | Out-Null }

Write-Host '[SYSTEM] Backup Destination:' -ForegroundColor Green
Write-Host "         $destPath`n" -ForegroundColor White

# ----------------------------------------------------------------
#  VIRTUAL DRIVE SETUP (DEFEATS MAX_PATH)
# ----------------------------------------------------------------
$virtDrive = $null
foreach ($letter in 'ZYXWVUTSRQPONMLKJIHGFE'.ToCharArray()) {
    if (-not (Test-Path "$($letter):")) {
        $candidate = "$($letter):"
        & subst $candidate $destPath 2>$null | Out-Null
        if ($LASTEXITCODE -eq 0 -and (Test-Path "$candidate\")) {
            $virtDrive = $candidate
            break
        }
    }
}

$syncTarget = if ($virtDrive) { "$virtDrive\" } else { $destPath.TrimEnd('\') + '\' }
if ($virtDrive) {
    Write-Host "[SYSTEM] Smart Virtual Drive -> $virtDrive\ mapped`n" -ForegroundColor DarkGray
} else {
    Write-Host "[SYSTEM] Sync Target  : $destPath`n" -ForegroundColor DarkGray
}

$RunspacePool  = $null
$cancelHandler = $null
$hadFatalError = $false
$global:JigarAbort = $false
$failedFiles   = [System.Collections.Generic.List[string]]::new()
$syncedFiles   = [System.Collections.Generic.List[object]]::new()
$iconPath      = Join-Path $PSScriptRoot 'logo.ico'

$ToPull        = $null
try {
    do {
    # ----------------------------------------------------------------
    #  FEATURE 5: GRACEFUL CTRL+C CANCELLATION HANDLER
    # ----------------------------------------------------------------
    $cancelHandler = [System.ConsoleCancelEventHandler]{
        param($sender, $e)
        $e.Cancel = $true   # Prevent immediate kill - we handle it ourselves
        $global:JigarAbort = $true
        Write-Host "`n`n[ABORT] Ctrl+C detected. Finishing current batch safely..." -ForegroundColor Red
    }
    [System.Console]::add_CancelKeyPress($cancelHandler)

    # ----------------------------------------------------------------
    #  3. PARSE IGNORE LIST (.ini)
    # ----------------------------------------------------------------
    $IgnorePatterns = @('^\./Android/data/', '^\./Android/obb/')
    $iniPath = Join-Path $PSScriptRoot 'directory-ignore-list.ini'

    if (Test-Path $iniPath) {
        $lines = Get-Content $iniPath -Encoding UTF8
        foreach ($line in $lines) {
            $line = ('' + $line).Trim()
            if ($line -match '^#' -or $line -eq '') { continue }
            $clean   = $line -replace '^/?(sdcard|storage/emulated/0)/', './'
            $clean   = $clean -replace '/$', ''
            if ($clean -eq '' -or $clean -eq '.') { continue }
            $escaped = [Regex]::Escape($clean)
            $IgnorePatterns += "^$escaped/"
            $IgnorePatterns += "^$escaped$"
        }
        Write-Host "[SYSTEM] Loaded $([int](($IgnorePatterns.Count - 2) / 2)) custom ignore rules from INI file." -ForegroundColor DarkCyan
    }

    # ----------------------------------------------------------------
    #  4. QUANTUM INDEXING (FAST SCAN)
    # ----------------------------------------------------------------
    Write-Host '[SCAN] Mapping Android Storage... (Please Wait)' -ForegroundColor Yellow

    $activeScanRoot = '/storage/emulated/0'
    $AndroidFiles   = @{}
    if ($isAdbRoot) {
        $activeScanRoot = '/data/media/0'
        $AndroidFiles = Invoke-JgrAndroidScan -AdbExe $adbExe -Serial $serial -TargetDir $activeScanRoot -UseSu $false
        if ($AndroidFiles.Count -eq 0) {
            $activeScanRoot = '/storage/emulated/0'
            $AndroidFiles = Invoke-JgrAndroidScan -AdbExe $adbExe -Serial $serial -TargetDir $activeScanRoot -UseSu $false
        }
    } elseif ($isSuRoot) {
        $activeScanRoot = '/data/media/0'
        $AndroidFiles = Invoke-JgrAndroidScan -AdbExe $adbExe -Serial $serial -TargetDir $activeScanRoot -UseSu $true
        if ($AndroidFiles.Count -eq 0) {
            $activeScanRoot = '/storage/emulated/0'
            $AndroidFiles = Invoke-JgrAndroidScan -AdbExe $adbExe -Serial $serial -TargetDir $activeScanRoot -UseSu $false
        }
    } else {
        $AndroidFiles = Invoke-JgrAndroidScan -AdbExe $adbExe -Serial $serial -TargetDir $activeScanRoot -UseSu $false
    }
    Write-Host "[SCAN] Found $($AndroidFiles.Count) total files on Android ($activeScanRoot)." -ForegroundColor Green

    Write-Host '[SCAN] Mapping Local PC Backup...' -ForegroundColor Yellow
    $LocalFiles = @{}
    $localScanBase = if ($virtDrive) { "$virtDrive\" } else { $destPath }
    $localScanBaseTrim = $localScanBase.TrimEnd('\')
    Get-ChildItem -Path $localScanBase -File -Recurse -Force -ErrorAction SilentlyContinue | ForEach-Object {
        if ($_.FullName.Length -gt ($localScanBaseTrim.Length + 1)) {
            $relPath = $_.FullName.Substring($localScanBaseTrim.Length + 1) -replace '\\', '/'
            $LocalFiles['./' + $relPath] = [long]$_.Length
        }
    }
    Write-Host "[SCAN] Found $($LocalFiles.Count) files currently on PC.`n" -ForegroundColor Green

    # ----------------------------------------------------------------
    #  4.5  INTERACTIVE EXCLUDE SUB-MENU
    # ----------------------------------------------------------------
    Write-Host '[FILTER] Customize which folders/files to EXCLUDE from this backup?' -ForegroundColor Yellow
    Write-Host '         (Opens a folder/file picker - press N to back up everything)' -ForegroundColor DarkGray
    $filterChoice = 'N'
    if ($NonInteractive) {
        Write-Host '         [AUTO-SKIP] Non-interactive mode active, backing up everything.' -ForegroundColor Green
    } else {
        $filterChoice = Read-Host '         Launch exclude menu? [Y/N]'
    }
    $ExcludeNodeStates = $null
    if (('' + $filterChoice).Trim().ToUpperInvariant() -eq 'Y') {
        Write-Host '[FILTER] Building Android file tree for selection...' -ForegroundColor DarkCyan
        $MenuFiles = [System.Collections.Generic.List[string]]::new()
        foreach ($key in $AndroidFiles.Keys) {
            $skip = $false
            foreach ($pattern in $IgnorePatterns) {
                if ($key -match $pattern) { $skip = $true; break }
            }
            if (-not $skip) { [void]$MenuFiles.Add($key) }
        }

        if ($MenuFiles.Count -eq 0) {
            Write-Host '[FILTER] No eligible files found to display.' -ForegroundColor DarkGray
        } else {
            $ExcludeNodeStates = Show-JigarExcludeMenu `
                -FormTitle 'JigarSmartSync  -  Select Items to EXCLUDE from Backup' `
                -FilePaths ([string[]]($MenuFiles | Sort-Object)) `
                -IconPath $iconPath
            if ($null -eq $ExcludeNodeStates) {
                Write-Host '[FILTER] Skipped - backing up everything.' -ForegroundColor DarkGray
            } else {
                $excCount = @($ExcludeNodeStates.Values | Where-Object { $_ -eq $true }).Count
                Write-Host "[FILTER] $excCount item(s) marked for exclusion." -ForegroundColor Yellow
            }
        }
    }

    # ----------------------------------------------------------------
    #  5. CALCULATE DELTA (RESPECTING IGNORE LIST + INTERACTIVE FILTER)
    # ----------------------------------------------------------------
    $ToPull = [System.Collections.Generic.List[string]]::new()
    foreach ($key in $AndroidFiles.Keys) {
        $androidSize = [long]$AndroidFiles[$key]

        $skip = $false
        foreach ($pattern in $IgnorePatterns) {
            if ($key -match $pattern) { $skip = $true; break }
        }
        if ($skip) { continue }

        if ($ExcludeNodeStates -and $ExcludeNodeStates.Count -gt 0) {
            if (Test-JgrExcluded -RelPath $key -NodeStates $ExcludeNodeStates) { continue }
        }

        $pcKey = './' + (ConvertTo-JgrWindowsRelPath -RelPath $key)
        if (-not $LocalFiles.ContainsKey($pcKey) -or $LocalFiles[$pcKey] -ne $androidSize) {
            $ToPull.Add($key)
        }
    }

    $totalFiles = $ToPull.Count
    if ($totalFiles -eq 0) {
        Write-Host '==============================================================' -ForegroundColor Green
        Write-Host ' YOUR PC IS 100% IN SYNC. NO NEW FILES TO DOWNLOAD.'           -ForegroundColor Green
        Write-Host "==============================================================`n" -ForegroundColor Green
        break
    }
    Write-Host "[SYNC] Queued $totalFiles missing or modified files for download." -ForegroundColor Magenta

    [long]$totalBytes = 0
    foreach ($file in $ToPull) {
        if ($AndroidFiles.ContainsKey($file)) {
            $totalBytes += [long]$AndroidFiles[$file]
        }
    }
    $totalSizeFormatted = Format-JgrSize -Bytes $totalBytes

    # ----------------------------------------------------------------
    #  6. THE MULTI-THREADED TITAN PULL ENGINE (SMART PATHING + 3-STAGE FALLBACK)
    # ----------------------------------------------------------------
    Write-Host '[SYNC] Pre-allocating directory trees natively...' -ForegroundColor DarkGray
    $uniqueDirs = @{}
    foreach ($file in $ToPull) {
        $safeWinPath = (ConvertTo-JgrWindowsRelPath -RelPath $file) -replace '/', '\'
        $dest = if ($virtDrive -and $safeWinPath -match '\\') {
            Join-Path $syncTarget $safeWinPath
        } else {
            Join-Path $destPath $safeWinPath
        }
        $destFolder = [System.IO.Path]::GetDirectoryName($dest)
        if ($destFolder) { $uniqueDirs[$destFolder] = $true }
    }
    foreach ($folder in $uniqueDirs.Keys) {
        if (-not [System.IO.Directory]::Exists($folder)) {
            [void][System.IO.Directory]::CreateDirectory($folder)
        }
    }

    $MaxThreads = 20
    Write-Host "[SYNC] Engaging $($MaxThreads)x Parallel Titan Streams...`n" -ForegroundColor Yellow

    $logLock = [object]::new()
    $RunspacePool = [runspacefactory]::CreateRunspacePool(1, $MaxThreads)
    $RunspacePool.Open()

    $ScriptBlock = {
        param($adbExe, $serial, $src, $dest, $isAdbRoot, $isSuRoot, $busyboxPath, $logsDir, $logLock)

        function Quote-WinArg([AllowEmptyString()][string]$Arg) {
            if ($null -eq $Arg -or $Arg.Length -eq 0) { return '""' }
            if ($Arg -notmatch '[\s"]') { return $Arg }
            $sb = [System.Text.StringBuilder]::new()
            [void]$sb.Append('"')
            $bs = 0
            foreach ($ch in $Arg.ToCharArray()) {
                if ($ch -eq '\') { $bs++ }
                elseif ($ch -eq '"') {
                    if ($bs -gt 0) { [void]$sb.Append('\', $bs * 2) }
                    $bs = 0
                    [void]$sb.Append('\"')
                } else {
                    if ($bs -gt 0) { [void]$sb.Append('\', $bs) }
                    $bs = 0
                    [void]$sb.Append($ch)
                }
            }
            if ($bs -gt 0) { [void]$sb.Append('\', $bs * 2) }
            [void]$sb.Append('"')
            return $sb.ToString()
        }

        function Quote-Posix([AllowEmptyString()][string]$Val) {
            return "'" + ($Val -replace "'", "'\''") + "'"
        }

        function Run-Adb([string[]]$AdbArgs) {
            $pi = New-Object System.Diagnostics.ProcessStartInfo
            $pi.FileName = $adbExe
            $pi.Arguments = ($AdbArgs | ForEach-Object { Quote-WinArg $_ }) -join ' '
            $pi.UseShellExecute = $false
            $pi.CreateNoWindow = $true
            $pi.RedirectStandardOutput = $true
            $pi.RedirectStandardError  = $true
            $pr = $null
            try {
                $pr = [System.Diagnostics.Process]::Start($pi)
                if ($null -eq $pr) { return -1 }
                $errTask = $pr.StandardError.ReadToEndAsync()
                [void]$pr.StandardOutput.ReadToEnd()
                [void]$errTask.GetAwaiter().GetResult()
                $pr.WaitForExit()
                return $pr.ExitCode
            } catch {
                return -1
            } finally {
                if ($null -ne $pr) { $pr.Dispose() }
            }
        }

        $errFile = [System.IO.Path]::Combine($logsDir, 'err.txt')
        $LogErr = {
            param($msg)
            [System.Threading.Monitor]::Enter($logLock)
            try {
                [System.IO.File]::AppendAllText($errFile, "$(Get-Date -Format 'yyyy-MM-dd HH:mm:ss') $msg`n")
            } finally {
                [System.Threading.Monitor]::Exit($logLock)
            }
        }

        # ATTEMPT 1: Standard Pull
        $pullSrc = $src
        if ($isAdbRoot) {
            $pullSrc = $src -replace '^(/sdcard|/storage/emulated/0)', '/data/media/0'
        }
        if ((Run-Adb @('-s', $serial, 'pull', $pullSrc, $dest)) -eq 0) {
            return 0
        }

        # ATTEMPT 2: PC-Side Temp Pull (bypasses ADB virtual drive bugs)
        $pcTemp = [System.IO.Path]::GetTempFileName()
        try {
            if ((Run-Adb @('-s', $serial, 'pull', $pullSrc, $pcTemp)) -eq 0) {
                try {
                    [System.IO.File]::Copy($pcTemp, $dest, $true)
                    return 0
                } catch {
                    & $LogErr "PC-side Copy exception (Attempt 2) dst=$dest : $_"
                    return 5
                }
            }
        } finally {
            if ([System.IO.File]::Exists($pcTemp)) {
                try { [System.IO.File]::Delete($pcTemp) } catch {}
            }
        }

        # ATTEMPT 3: Root Global Mount Fallback (native ADB root or su)
        if (-not $isAdbRoot -and -not $isSuRoot) {
            return 1
        }

        $uuid = [guid]::NewGuid().ToString().Substring(0, 8)
        $androidTmp = "/data/local/tmp/jgr_$uuid"
        $rootSrc = $src -replace '^(/sdcard|/storage/emulated/0)', '/data/media/0'
        $cpBin = if ($busyboxPath) { (Quote-Posix $busyboxPath) + ' cp' } else { 'cp' }
        $innerCmd = "$cpBin $(Quote-Posix $rootSrc) $(Quote-Posix $androidTmp) && chmod 644 $(Quote-Posix $androidTmp)"
        $shellCmd = if ($isAdbRoot) { $innerCmd } else { 'su -c ' + (Quote-Posix $innerCmd) }

        if ((Run-Adb @('-s', $serial, 'shell', $shellCmd)) -eq 0) {
            $pcTemp2 = [System.IO.Path]::GetTempFileName()
            try {
                $pullExit = Run-Adb @('-s', $serial, 'pull', $androidTmp, $pcTemp2)
                if ($pullExit -eq 0) {
                    try {
                        [System.IO.File]::Copy($pcTemp2, $dest, $true)
                        return 0
                    } catch {
                        & $LogErr "Copy exception (Attempt 3) dst=$dest : $_"
                        return 5
                    }
                } else {
                    & $LogErr "Attempt 3 pull failed, ExitCode=$pullExit src=$src"
                    return $pullExit
                }
            } finally {
                if ([System.IO.File]::Exists($pcTemp2)) {
                    try { [System.IO.File]::Delete($pcTemp2) } catch {}
                }
                [void](Run-Adb @('-s', $serial, 'shell', "rm -f $(Quote-Posix $androidTmp) 2>/dev/null"))
            }
        } else {
            & $LogErr "Attempt 3 copy failed src=$src"
        }

        return 1
    }

    $ActiveJobs     = [System.Collections.Generic.List[psobject]]::new()
    $completedCount = 0
    [long]$completedBytes = 0
    $syncWatch      = [System.Diagnostics.Stopwatch]::StartNew()

    $UpdateProgress = {
        $elapsed = $syncWatch.Elapsed.TotalSeconds
        $speedMBs = if ($elapsed -gt 0) { ($completedBytes / 1MB) / $elapsed } else { 0 }
        $completedSizeFormatted = Format-JgrSize -Bytes $completedBytes
        $speedText = '{0:N2} MB/s' -f $speedMBs
        $statusText = "[$completedCount / $totalFiles] ($completedSizeFormatted / $totalSizeFormatted) @ $speedText"
        Write-Progress -Activity "$($MaxThreads)x Multi-Threaded Titan Pull" -Status $statusText -PercentComplete (($completedCount / $totalFiles) * 100)
    }

    $CollectCompleted = {
        $done = @($ActiveJobs | Where-Object { $_.Async.IsCompleted })
        foreach ($d in $done) {
            $exitCode = 1
            try {
                $rawResult = $d.PS.EndInvoke($d.Async)
                if ($null -ne $rawResult) {
                    if ($rawResult -is [System.Collections.ICollection] -or $rawResult -is [array]) {
                        if ($rawResult.Count -gt 0) { $exitCode = [int]$rawResult[-1] }
                    } else {
                        $exitCode = [int]$rawResult
                    }
                }
            } catch {
                $exitCode = 1
            } finally {
                $d.PS.Dispose()
            }

            $fileKey = './' + $d.File
            $fileSize = if ($AndroidFiles.ContainsKey($fileKey)) { [long]$AndroidFiles[$fileKey] } else { 0 }
            if ($exitCode -eq 0) {
                $syncedFiles.Add([PSCustomObject]@{ name = $d.File; size = $fileSize })
                $completedBytes += $fileSize
            } else {
                $failedFiles.Add($d.File)
            }
            $completedCount++
        }
        if ($done.Count -gt 0) {
            $remaining = @($ActiveJobs | Where-Object { -not $_.Async.IsCompleted })
            $ActiveJobs.Clear()
            foreach ($r in $remaining) { [void]$ActiveJobs.Add($r) }
        }
        return $done.Count
    }

    foreach ($file in $ToPull) {
        if ($global:JigarAbort) { break }

        $cleanPath   = $file.Substring(2)
        $src         = "$activeScanRoot/$cleanPath"
        $safeWinPath = (ConvertTo-JgrWindowsRelPath -RelPath $file) -replace '/', '\'

        $dest = if ($virtDrive -and $safeWinPath -match '\\') {
            Join-Path $syncTarget $safeWinPath
        } else {
            Join-Path $destPath $safeWinPath
        }

        $PSInstance = [powershell]::Create().AddScript($ScriptBlock).
            AddArgument($adbExe).AddArgument($serial).AddArgument($src).AddArgument($dest).
            AddArgument($isAdbRoot).AddArgument($isSuRoot).AddArgument($busyboxPath).
            AddArgument($LogsDir).AddArgument($logLock)
        $PSInstance.RunspacePool = $RunspacePool

        $ActiveJobs.Add([PSCustomObject]@{
            PS    = $PSInstance
            Async = $PSInstance.BeginInvoke()
            File  = $cleanPath
        })

        while ($ActiveJobs.Count -ge ($MaxThreads * 2)) {
            $finishedNow = & $CollectCompleted
            if ($finishedNow -eq 0) { Start-Sleep -Milliseconds 50 }
            if ($completedCount % 5 -eq 0 -or $ActiveJobs.Count -lt ($MaxThreads * 2)) {
                & $UpdateProgress
            }
            if ($global:JigarAbort) { break }
        }
    }

    # Drain remaining in-flight jobs
    while ($ActiveJobs.Count -gt 0) {
        $finishedNow = & $CollectCompleted
        if ($finishedNow -eq 0) { Start-Sleep -Milliseconds 100 }
        & $UpdateProgress
    }
    Write-Progress -Activity "$($MaxThreads)x Multi-Threaded Titan Pull" -Completed

    Update-JigarHtmlLog -BaseDir $baseBackupPath -Device $DeviceName -SyncedFiles $syncedFiles -IsAbort $global:JigarAbort

    if ($global:JigarAbort) {
        Write-Host "`n[ABORT] Initiating graceful termination sequence..." -ForegroundColor Red
    }
    } while ($false)
} catch {
    $hadFatalError = $true
    Write-Host "`n[FATAL] Unexpected error: $($_.Exception.Message)" -ForegroundColor Red
} finally {
    if ($null -ne $cancelHandler) {
        try { [System.Console]::remove_CancelKeyPress($cancelHandler) } catch {}
    }

    if ($null -ne $RunspacePool) {
        if ($global:JigarAbort) { Write-Host "`n[ABORT] Closing runspace pool..." -ForegroundColor Red }
        try {
            $RunspacePool.Close()
            $RunspacePool.Dispose()
        } catch {}
    }

    if ($virtDrive) {
        if ($global:JigarAbort) { Write-Host '[ABORT] Unmounting virtual drive...' -ForegroundColor Red }
        $unmounted = Remove-JgrSubstDrive -Drive $virtDrive -Retries 5 -DelayMs 200
        if (-not $unmounted) {
            Write-Host "[WARNING] Could not unmount virtual drive $virtDrive. Run 'subst $virtDrive /D' after closing Explorer windows." -ForegroundColor Yellow
        }
    }

    if ($global:JigarAbort -and $serial -and $adbExe) {
        Write-Host '[ABORT] Cleaning up abandoned ADB temp files (jgr_*)...' -ForegroundColor Yellow
        [void](Invoke-JgrAdb -AdbExe $adbExe -Arguments @('-s', $serial, 'shell', 'rm -f /data/local/tmp/jgr_* 2>/dev/null'))
        Write-Host "`n[DONE] Process aborted safely. Temp files cleaned up." -ForegroundColor Green
    }
}

# ----------------------------------------------------------------
#  7. SUMMARY
# ----------------------------------------------------------------
if ($global:JigarAbort -or $hadFatalError) {
    Write-Host "`n[LOG] Transcript saved to: $LogFile" -ForegroundColor DarkGray
    Stop-Transcript | Out-Null
    if (-not $NonInteractive) { [void](Read-Host "`nPress Enter to exit...") }
    exit 1
}

if ($ToPull -and $ToPull.Count -gt 0) {
    Write-Host "`n ==============================================================" -ForegroundColor Green
    Write-Host '   SYNC COMPLETED' -ForegroundColor Green
    Write-Host ' ==============================================================' -ForegroundColor Green
    Write-Host "   Saved to  : $destPath" -ForegroundColor DarkGray
    Write-Host "   Succeeded : $($syncedFiles.Count) file(s)" -ForegroundColor DarkGray

    if ($failedFiles.Count -gt 0) {
        Write-Host "`n[REPORT] $($failedFiles.Count) file(s) could not be transferred:" -ForegroundColor Yellow
        for ($i = 0; $i -lt [Math]::Min($failedFiles.Count, 15); $i++) {
            Write-Host "   > $($failedFiles[$i])" -ForegroundColor DarkRed
        }
        if ($failedFiles.Count -gt 15) {
            $failListFile = Join-Path $LogsDir "FailedSync_$LogTimestamp.txt"
            Write-JgrUtf8NoBom -Path $failListFile -Content (($failedFiles -join "`r`n") + "`r`n")
            Write-Host "   > ... and $($failedFiles.Count - 15) more (full list: $failListFile)" -ForegroundColor DarkRed
        }
    } else {
        Write-Host "`n[SUCCESS] 100% of files downloaded flawlessly!" -ForegroundColor Green
    }
}

Write-Host "`n[LOG] Transcript saved to: $LogFile" -ForegroundColor DarkGray
Stop-Transcript | Out-Null
if (-not $NonInteractive) { [void](Read-Host "`nPress Enter to exit...") }
