@echo off
setlocal enabledelayedexpansion
:: ========================================================
::  JIGAR TOOLS - UNIFIED GOD MODE (v2.1.0)
::  - 20x Parallel Titan Engine (Sync / Restore)
::  - Real-time Speed & Size Progress Bar
::  - Interactive WinForms TreeView Include / Exclude GUI
::  - Universal App Backup Helper (Device Status)
::  - Auto-Updater (STABLE / BETA channels) & Clean Exit
:: ========================================================

:: ---- 1. ADMIN ELEVATION --------------------------------
net session >nul 2>&1
if %errorLevel% neq 0 goto :Relaunch

:: ---- 2. DIRECTORY & ASSET LOCK ------------------------
cd /d "%~dp0"
set "TOOLS_DIR=%CD%"
set "ICON_FILE=%TOOLS_DIR%\logo.ico"
set "VERSION_FILE=%TOOLS_DIR%\.version"
set "DEFAULT_VERSION=v2.1.0"

:: Detect the REAL Desktop path (handles OneDrive and custom paths)
set "REAL_DESKTOP="
for /f "usebackq delims=" %%I in (`powershell -NoProfile -Command "[Environment]::GetFolderPath('Desktop')"`) do set "REAL_DESKTOP=%%I"
set "SHORTCUT=%REAL_DESKTOP%\Jigar Tools.lnk"

:: Read local version (set by updater or setup)
set "LOCAL_VERSION=%DEFAULT_VERSION%"
if exist "%VERSION_FILE%" (
    for /f "usebackq delims=" %%V in (`powershell -NoProfile -Command "$v = [System.IO.File]::ReadAllText($env:VERSION_FILE, [System.Text.Encoding]::UTF8).Trim(); if ($v) { $v }"`) do set "LOCAL_VERSION=%%V"
)

:: ---- 3. AUTO-SETUP CHECK -------------------------------
if exist "%SHORTCUT%" (
    if not exist "%VERSION_FILE%" (
        powershell -NoProfile -ExecutionPolicy Bypass -Command "[System.IO.File]::WriteAllText($env:VERSION_FILE, $env:LOCAL_VERSION, [System.Text.UTF8Encoding]::new($false))"
    )
    goto :Menu
)

cls
echo ========================================================
echo        JIGAR TOOLS - INITIAL SYSTEM AUDIT (%LOCAL_VERSION%)
echo ========================================================
echo.

echo [AUDIT] Checking Directory Content...
if not exist "%TOOLS_DIR%\JigarSmartSync.ps1" (
    echo   [FAIL] JigarSmartSync.ps1 missing.
    pause
    exit /b 1
)
echo   [OK] JigarSmartSync.ps1 found.
if not exist "%TOOLS_DIR%\JigarSmartRestore.ps1" (
    echo   [FAIL] JigarSmartRestore.ps1 missing.
    pause
    exit /b 1
)
echo   [OK] JigarSmartRestore.ps1 found.

echo.
echo [AUDIT] Checking Assets...
if exist "%ICON_FILE%" (echo   [OK] logo.ico found.) else (echo   [WARN] logo.ico missing.)

echo.
echo [AUDIT] Checking PowerShell Environment...
powershell -NoProfile -ExecutionPolicy Bypass -Command "if ($PSVersionTable.PSVersion.Major -ge 5) { Write-Host '  [OK] PS 5.1+ Active.' } else { Write-Host '  [FAIL] PS Outdated. Minimum: PS 5.1'; exit 1 }"
if %errorLevel% neq 0 goto :PSError

echo.
echo [AUDIT] Checking ADB Availability...
powershell -NoProfile -ExecutionPolicy Bypass -Command "$b = Join-Path $env:TOOLS_DIR 'bin\adb.exe'; if (Test-Path $b) { Write-Host '  [OK] Bundled ADB found in bin\.' } elseif (Get-Command adb -ErrorAction SilentlyContinue) { Write-Host '  [OK] ADB found in system PATH.' } else { Write-Host '  [WARN] ADB not found yet (will auto-download on first Sync/Restore).' }"

echo.
echo [+] Registering Jigar Tools to System PATH...
powershell -NoProfile -ExecutionPolicy Bypass -Command "$dir = $env:TOOLS_DIR.TrimEnd('\'); $oldPath = [Environment]::GetEnvironmentVariable('Path', 'Machine'); $parts = @(); if ($oldPath) { $parts = @($oldPath -split ';' | Where-Object { $_.Trim() -ne '' }) }; $exists = $false; foreach ($p in $parts) { if ($p.Trim().TrimEnd('\') -ieq $dir) { $exists = $true; break } }; if (-not $exists) { $parts += $dir; [Environment]::SetEnvironmentVariable('Path', ($parts -join ';'), 'Machine'); Write-Host '  [DONE] Path Registered.' } else { Write-Host '  [SKIP] Already in Path.' }"

echo.
echo [+] Writing version file (%LOCAL_VERSION%)...
powershell -NoProfile -ExecutionPolicy Bypass -Command "[System.IO.File]::WriteAllText($env:VERSION_FILE, $env:LOCAL_VERSION, [System.Text.UTF8Encoding]::new($false))"

echo.
echo [+] Planting the Flower (Desktop Shortcut)...
set "SELF_PATH=%~f0"
powershell -NoProfile -ExecutionPolicy Bypass -Command "$s=(New-Object -COM WScript.Shell).CreateShortcut($env:SHORTCUT);$s.TargetPath=$env:SELF_PATH;$s.WorkingDirectory=$env:TOOLS_DIR;if(Test-Path $env:ICON_FILE){$s.IconLocation=$env:ICON_FILE};$s.Save()"

echo.
echo ========================================================
echo  [SUCCESS] Setup Complete.
echo  [SUCCESS] Flower planted at: %REAL_DESKTOP%
echo  [ACTION]  Entering the God Mode Menu...
echo ========================================================
echo.
pause

:: ---- 4. MAIN GOD MODE MENU ----------------------------
:Menu
cls
echo ========================================================
echo        JIGAR TOOLS %LOCAL_VERSION%  -  MASTER CONTROL CENTER
echo ========================================================
echo.
echo  ARSENAL:
echo  [1] JIGARSYNC BACKUP     (20x Threads + 3-Stage Fallback)
echo  [2] JIGAR SMART RESTORE  (Full / Selective Folder Restore)
echo  [3] DEVICE STATUS ^& APP BACKUP HELPER
echo  [4] CHECK FOR UPDATES    (GitHub Auto-Updater)
echo  [5] EXIT                 (Kills ADB server + closes)
echo.
echo ========================================================
set "choice="
set /p choice=" Choose your weapon (1-5): "

if "!choice!"=="1" goto :Backup
if "!choice!"=="2" goto :Restore
if "!choice!"=="3" goto :DeviceStatus
if "!choice!"=="4" goto :CheckUpdate
if "!choice!"=="5" goto :Exit
echo.
echo [ERROR] Invalid choice. Try again.
echo.
timeout /t 2 >nul
goto :Menu

:: ---- DEVICE STATUS ------------------------------------
:DeviceStatus
cls
echo ========================================================
echo        DEVICE STATUS ^& APP BACKUP HELPER
echo ========================================================
echo.
echo [CHECK] Scanning for connected devices...
echo.

powershell -NoProfile -ExecutionPolicy Bypass -Command ^
    "$binAdb = Join-Path $env:TOOLS_DIR 'bin\adb.exe';" ^
    "$sysAdb = Get-Command adb -ErrorAction SilentlyContinue;" ^
    "$adb = if (Test-Path $binAdb) { $binAdb } elseif ($sysAdb) { $sysAdb.Source } else { $null };" ^
    "if (-not $adb) {" ^
    "  Write-Host '[WARN] ADB is not installed yet.' -ForegroundColor Yellow;" ^
    "  Write-Host '       Run option [1] or [2] once to auto-download Official Android Platform-Tools.' -ForegroundColor Gray;" ^
    "  exit 0" ^
    "};" ^
    "& $adb start-server *> $null;" ^
    "$devices = @(& $adb devices 2>$null | Select-String '\tdevice$');" ^
    "if ($devices.Count -eq 0) {" ^
    "  Write-Host '[ERROR] No Android device detected.' -ForegroundColor Red;" ^
    "  Write-Host '';" ^
    "  Write-Host 'TROUBLESHOOTING:' -ForegroundColor Yellow;" ^
    "  Write-Host '  1. Connect phone via USB' -ForegroundColor Gray;" ^
    "  Write-Host '  2. Enable USB Debugging on phone' -ForegroundColor Gray;" ^
    "  Write-Host '  3. Tap ALLOW when prompted' -ForegroundColor Gray;" ^
    "  Write-Host '  4. Select File Transfer mode' -ForegroundColor Gray;" ^
    "  Write-Host '  5. Keep screen UNLOCKED' -ForegroundColor Gray" ^
    "} else {" ^
    "  Write-Host '[SUCCESS] Device(s) detected.' -ForegroundColor Green;" ^
    "  Write-Host '';" ^
    "  foreach ($line in $devices) {" ^
    "    $serial = $line.ToString().Split([char]9)[0].Trim();" ^
    "    Write-Host ('  + Serial  : ' + $serial) -ForegroundColor Cyan;" ^
    "    $model = (('' + ((& $adb -s $serial shell 'getprop ro.product.model' 2>$null) -join ' ')).Trim());" ^
    "    if ($model) { Write-Host ('    Model   : ' + $model) -ForegroundColor Gray };" ^
    "    $androidVer = (('' + ((& $adb -s $serial shell 'getprop ro.build.version.release' 2>$null) -join ' ')).Trim());" ^
    "    if ($androidVer) { Write-Host ('    Android : ' + $androidVer) -ForegroundColor Gray };" ^
    "    $brand = (('' + ((& $adb -s $serial shell 'getprop ro.product.brand' 2>$null) -join ' ')).Trim()).ToLowerInvariant();" ^
    "    $manufacturer = (('' + ((& $adb -s $serial shell 'getprop ro.product.manufacturer' 2>$null) -join ' ')).Trim()).ToLowerInvariant();" ^
    "    $brandName = if ([string]::IsNullOrWhiteSpace($brand)) { 'unknown' } else { $brand };" ^
    "    Write-Host ('    Brand   : ' + $brandName.ToUpperInvariant()) -ForegroundColor Gray;" ^
    "    $idOut = ('' + ((& $adb -s $serial shell 'id' 2>$null) -join ' '));" ^
    "    $rootStr = 'Non-Rooted';" ^
    "    if ($idOut -match 'uid=0\(root\)') { $rootStr = 'Native ADB Root' } else { $suOut = ('' + ((& $adb -s $serial shell 'su -c id' 2>$null) -join ' ')); if ($suOut -match 'uid=0\(root\)') { $rootStr = 'Root (su)' } };" ^
    "    Write-Host ('    Root    : ' + $rootStr) -ForegroundColor Gray;" ^
    "    Write-Host '';" ^
    "    Write-Host '    [APP BACKUP HELPER]' -ForegroundColor Magenta;" ^
    "    $isColorOs = $false;" ^
    "    if ($brand -match 'xiaomi|redmi|poco' -or $manufacturer -match 'xiaomi|redmi|poco') {" ^
    "      Write-Host '      1. Go to Settings -> About Phone -> Back up and restore -> Mobile device.' -ForegroundColor White;" ^
    "      Write-Host '      2. Create a local backup (Saves to /sdcard/MIUI/backup/AllBackup).' -ForegroundColor White;" ^
    "    } elseif ($brand -match 'oppo|oneplus|realme' -or $manufacturer -match 'oppo|oneplus|realme') {" ^
    "      $isColorOs = $true;" ^
    "      Write-Host '      1. Go to Settings -> Additional Settings -> Back up and reset -> Back up & migrate -> Local backup.' -ForegroundColor White;" ^
    "      Write-Host '      2. Create a backup (Saves to /sdcard/Android/data/com.coloros.backuprestore/).' -ForegroundColor White;" ^
    "    } elseif ($brand -match 'huawei|honor' -or $manufacturer -match 'huawei|honor') {" ^
    "      Write-Host '      1. Go to Settings -> System & updates -> Backup & restore -> Data backup.' -ForegroundColor White;" ^
    "      Write-Host '      2. Create a backup (Saves to /sdcard/Huawei/Backup).' -ForegroundColor White;" ^
    "    } elseif ($brand -match 'samsung' -or $manufacturer -match 'samsung') {" ^
    "      Write-Host '      1. Go to Settings -> Accounts and backup -> External storage transfer (Smart Switch).' -ForegroundColor White;" ^
    "      Write-Host '      2. Create a backup (Saves to /sdcard/SmartSwitch or /sdcard/Backup).' -ForegroundColor White;" ^
    "    } elseif ($brand -match 'vivo|iqoo' -or $manufacturer -match 'vivo|iqoo') {" ^
    "      Write-Host '      1. Go to Settings -> System management -> Backup & Reset -> Local backup.' -ForegroundColor White;" ^
    "      Write-Host '      2. Create a backup (Saves to /sdcard/Backup).' -ForegroundColor White;" ^
    "    } else {" ^
    "      Write-Host '      1. Go to Settings and search for Backup.' -ForegroundColor White;" ^
    "      Write-Host '      2. Look for an option to create a local device backup to your internal storage.' -ForegroundColor White;" ^
    "    };" ^
    "    Write-Host '';" ^
    "    $dirsToCheck = @('/sdcard/MIUI/backup/AllBackup','/sdcard/Android/data/com.coloros.backuprestore/','/sdcard/Huawei/Backup','/sdcard/SmartSwitch','/sdcard/Backup');" ^
    "    $foundDirs = @();" ^
    "    foreach ($d in $dirsToCheck) {" ^
    "      $check = (('' + ((& $adb -s $serial shell ('if [ -d ' + [char]39 + $d + [char]39 + ' ]; then echo exists; fi') 2>$null) -join ' ')).Trim());" ^
    "      if ($check -eq 'exists') { $foundDirs += $d }" ^
    "    };" ^
    "    if ($foundDirs.Count -gt 0) {" ^
    "      Write-Host '    Found existing backup folders:' -ForegroundColor Yellow;" ^
    "      foreach ($fd in $foundDirs) { Write-Host ('      - ' + $fd) -ForegroundColor Yellow }" ^
    "    } else {" ^
    "      Write-Host '    No standard backup folders found on device.' -ForegroundColor DarkGray;" ^
    "    };" ^
    "    Write-Host '';" ^
    "    if ($isColorOs) {" ^
    "      Write-Host '    NOTE: /sdcard/Android/data/ is excluded by default on JigarSync (and restricted on Android 11+).' -ForegroundColor Yellow;" ^
    "      Write-Host '          Copy that backup folder to /sdcard/Download/ before running JigarSync so it gets backed up!' -ForegroundColor Yellow;" ^
    "    } else {" ^
    "      Write-Host '    NOTE: Standard /sdcard/ backup folders (outside Android/data and Android/obb) are included automatically.' -ForegroundColor Cyan;" ^
    "    };" ^
    "  }" ^
    "}"

echo.
pause
goto :Menu

:: ---- BACKUP -------------------------------------------
:Backup
cls
if not exist "%TOOLS_DIR%\JigarSmartSync.ps1" (
    echo [ERROR] JigarSmartSync.ps1 not found in %TOOLS_DIR%
    pause
    goto :Menu
)
echo.
echo [ACTION] Launching JIGARSYNC BACKUP...
echo [INFO]   Ensure your phone is connected and screen is UNLOCKED
echo.
timeout /t 2 >nul
powershell -NoProfile -ExecutionPolicy Bypass -File "%TOOLS_DIR%\JigarSmartSync.ps1"
pause
goto :Menu

:: ---- RESTORE ------------------------------------------
:Restore
cls
if not exist "%TOOLS_DIR%\JigarSmartRestore.ps1" (
    echo [ERROR] JigarSmartRestore.ps1 not found in %TOOLS_DIR%
    pause
    goto :Menu
)
echo.
echo [ACTION] Launching JIGAR SMART RESTORE...
echo [INFO]   Ensure your phone is connected and screen is UNLOCKED
echo [INFO]   You will be prompted to select your backup folder
echo.
timeout /t 2 >nul
powershell -NoProfile -ExecutionPolicy Bypass -File "%TOOLS_DIR%\JigarSmartRestore.ps1"
pause
goto :Menu

:: ---- AUTO-UPDATER -------------------------------------
:CheckUpdate
cls
echo ========================================================
echo        JIGAR TOOLS  -  AUTO-UPDATER
echo        Checking: github.com/official-Arvind/jigar-tools
echo ========================================================
echo.
echo [UPDATE] Querying GitHub API for releases...
echo.

powershell -NoProfile -ExecutionPolicy Bypass -Command ^
    "$localVer = $env:DEFAULT_VERSION;" ^
    "if (Test-Path $env:VERSION_FILE) { $vc = [System.IO.File]::ReadAllText($env:VERSION_FILE, [System.Text.Encoding]::UTF8).Trim(); if ($vc) { $localVer = $vc } };" ^
    "Write-Host ('  Local Version : ' + $localVer) -ForegroundColor Cyan;" ^
    "Write-Host '';" ^
    "Write-Host '  [1] STABLE Release Channel' -ForegroundColor Green;" ^
    "Write-Host '  [2] BETA Release Channel' -ForegroundColor Magenta;" ^
    "Write-Host '';" ^
    "$chan = ('' + (Read-Host '  Select Update Channel (1-2)')).Trim();" ^
    "if ($chan -ne '1' -and $chan -ne '2') { Write-Host '  [ERROR] Invalid channel selected.' -ForegroundColor Red; exit 1 };" ^
    "Write-Host '';" ^
    "Write-Host '  Fetching available releases from GitHub...' -ForegroundColor Yellow;" ^
    "$api = 'https://api.github.com/repos/official-Arvind/jigar-tools/releases';" ^
    "$headers = @{ 'User-Agent' = 'Jigar-Tools-Updater' };" ^
    "$tmpZip = Join-Path $env:TEMP 'jigar_update.zip';" ^
    "$tmpDir = Join-Path $env:TEMP 'jigar_update_extract';" ^
    "try {" ^
    "  [Net.ServicePointManager]::SecurityProtocol = [Net.ServicePointManager]::SecurityProtocol -bor [Net.SecurityProtocolType]::Tls12;" ^
    "  $allRel = @((Invoke-RestMethod -Uri $api -Headers $headers -UseBasicParsing -ErrorAction Stop) | Where-Object { -not $_.draft });" ^
    "  if ($chan -eq '1') { $filtered = @($allRel | Where-Object { -not $_.prerelease -and $_.tag_name -notmatch '(?i)beta' }) } else { $filtered = @($allRel | Where-Object { $_.prerelease -or $_.tag_name -match '(?i)beta' }) };" ^
    "  if ($filtered.Count -eq 0) { Write-Host '  [INFO] No releases found for this channel.' -ForegroundColor Yellow; exit 0 };" ^
    "  Write-Host '';" ^
    "  Write-Host '  AVAILABLE VERSIONS:' -ForegroundColor Cyan;" ^
    "  $arr = @($filtered | Select-Object -First 10);" ^
    "  for ($i = 0; $i -lt $arr.Count; $i++) {" ^
    "    Write-Host ('    [' + ($i + 1) + '] ' + $arr[$i].tag_name + '  -  ' + $arr[$i].name) -ForegroundColor White;" ^
    "  };" ^
    "  Write-Host '';" ^
    "  $sel = ('' + (Read-Host ('  Select version to install (1-' + $arr.Count + ') or ''Q'' to quit'))).Trim();" ^
    "  if ($sel.ToUpperInvariant() -eq 'Q') { exit 0 };" ^
    "  if ($sel -notmatch '^\d+$') { Write-Host '  [ERROR] Invalid selection.' -ForegroundColor Red; exit 1 };" ^
    "  $idx = [int]$sel;" ^
    "  if ($idx -lt 1 -or $idx -gt $arr.Count) { Write-Host '  [ERROR] Invalid selection.' -ForegroundColor Red; exit 1 };" ^
    "  $rel = $arr[$idx - 1];" ^
    "  $remoteVer = ('' + $rel.tag_name).Trim();" ^
    "  $zipAsset = $rel.assets | Where-Object { $_.name -like '*.zip' } | Select-Object -First 1;" ^
    "  $zipUrl = if ($zipAsset) { $zipAsset.browser_download_url } else { $rel.zipball_url };" ^
    "  if (-not $zipUrl) { Write-Host '  [ERROR] No downloadable ZIP found for this release.' -ForegroundColor Red; exit 1 };" ^
    "  Write-Host '';" ^
    "  Write-Host ('  [UPDATE INITIATED]  ' + $localVer + '  ->  ' + $remoteVer) -ForegroundColor Yellow;" ^
    "  Write-Host '';" ^
    "  Write-Host '  [1/4] Downloading release ZIP...' -ForegroundColor Yellow;" ^
    "  if (Test-Path $tmpDir) { Remove-Item $tmpDir -Recurse -Force -ErrorAction SilentlyContinue };" ^
    "  if (Test-Path $tmpZip) { Remove-Item $tmpZip -Force -ErrorAction SilentlyContinue };" ^
    "  Invoke-WebRequest -Uri $zipUrl -Headers $headers -OutFile $tmpZip -UseBasicParsing -ErrorAction Stop;" ^
    "  Write-Host '  [2/4] Extracting...' -ForegroundColor Yellow;" ^
    "  Expand-Archive -Path $tmpZip -DestinationPath $tmpDir -Force -ErrorAction Stop;" ^
    "  $root = [System.IO.DirectoryInfo]$tmpDir;" ^
    "  if (-not (Test-Path (Join-Path $root.FullName 'Jigar_Tools_Setup.bat'))) {" ^
    "    $sub = Get-ChildItem $tmpDir -Directory | Where-Object { Test-Path (Join-Path $_.FullName 'Jigar_Tools_Setup.bat') } | Select-Object -First 1;" ^
    "    if ($sub) { $root = $sub } else { throw 'Downloaded archive does not contain Jigar_Tools_Setup.bat.' }" ^
    "  };" ^
    "  Write-Host '  [3/4] Installing (preserving backups + config)...' -ForegroundColor Yellow;" ^
    "  $toolsDir = $env:TOOLS_DIR;" ^
    "  $preservePat = @('settings.json','.version','Logs','*.log','directory-ignore-list.ini','bin');" ^
    "  Get-ChildItem $root.FullName | ForEach-Object {" ^
    "    $name = $_.Name;" ^
    "    $keep = $false;" ^
    "    foreach ($pat in $preservePat) { if ($name -like $pat) { $keep = $true; break } };" ^
    "    if ($keep) { Write-Host ('    [PRESERVED] ' + $name) -ForegroundColor DarkGray; return };" ^
    "    $dst = Join-Path $toolsDir $name;" ^
    "    if ($name -eq 'Jigar_Tools_Setup.bat') { $dst = Join-Path $toolsDir 'Jigar_Tools_Setup_New.bat' };" ^
    "    if ($_.PSIsContainer) {" ^
    "      if (-not (Test-Path $dst)) { New-Item -ItemType Directory -Force -Path $dst | Out-Null };" ^
    "      Copy-Item (Join-Path $_.FullName '*') $dst -Recurse -Force" ^
    "    } else { Copy-Item $_.FullName $dst -Force };" ^
    "    Write-Host ('    [UPDATED] ' + $name) -ForegroundColor Gray" ^
    "  };" ^
    "  [System.IO.File]::WriteAllText((Join-Path $toolsDir '.version'), $remoteVer, [System.Text.UTF8Encoding]::new($false));" ^
    "  Remove-Item $tmpZip, $tmpDir -Recurse -Force -ErrorAction SilentlyContinue;" ^
    "  Write-Host '';" ^
    "  Write-Host ('  [4/4] Update to ' + $remoteVer + ' complete.') -ForegroundColor Green;" ^
    "  Write-Host '        Relaunching Jigar Tools...' -ForegroundColor Cyan;" ^
    "  Start-Sleep -Seconds 2;" ^
    "  $setupCur = Join-Path $toolsDir 'Jigar_Tools_Setup.bat';" ^
    "  $setupNew = Join-Path $toolsDir 'Jigar_Tools_Setup_New.bat';" ^
    "  $q = [char]34;" ^
    "  $swapCmd = '/c timeout /t 2 >nul & ';" ^
    "  if (Test-Path $setupNew) { $swapCmd += 'move /y ' + $q + $setupNew + $q + ' ' + $q + $setupCur + $q + ' >nul & ' };" ^
    "  $swapCmd += 'start ' + $q + $q + ' ' + $q + $setupCur + $q;" ^
    "  Start-Process -FilePath 'cmd.exe' -WorkingDirectory $toolsDir -ArgumentList $swapCmd;" ^
    "  exit 99" ^
    "} catch {" ^
    "  Remove-Item $tmpZip, $tmpDir -Recurse -Force -ErrorAction SilentlyContinue;" ^
    "  Write-Host ('  [ERROR] Update failed: ' + $_.Exception.Message) -ForegroundColor Red;" ^
    "  Write-Host '  Check your internet connection and try again.' -ForegroundColor DarkGray;" ^
    "  exit 1" ^
    "}"

:: If updater returned 99 it relaunched itself -- close this instance
if %errorLevel% equ 99 exit /b 0

echo.
pause
goto :Menu

:: ---- EXIT WITH ADB CLEANUP ----------------------------
:Exit
cls
echo.
echo ========================================================
echo        JIGAR TOOLS  -  SHUTDOWN SEQUENCE
echo ========================================================
echo.
echo  [SHUTDOWN] Killing ADB server daemon...

:: Try bundled ADB first, fall back to system ADB
set "ADB_EXE=%TOOLS_DIR%\bin\adb.exe"
if exist "%ADB_EXE%" (
    "%ADB_EXE%" kill-server >nul 2>&1
) else (
    where adb >nul 2>&1
    if !errorLevel! equ 0 ( adb kill-server >nul 2>&1 )
)

:: Verify the ADB process is gone
timeout /t 1 >nul
tasklist /fi "imagename eq adb.exe" 2>nul | find /i "adb.exe" >nul
if %errorLevel% equ 0 (
    echo  [WARNING] ADB process still detected. Force-killing...
    taskkill /im adb.exe /f >nul 2>&1
    timeout /t 1 >nul
    tasklist /fi "imagename eq adb.exe" 2>nul | find /i "adb.exe" >nul
    if !errorLevel! equ 0 (
        echo  [WARN] Could not fully terminate ADB. It may restart on next use.
    ) else (
        echo  [OK] ADB server shutdown confirmed.
    )
) else (
    echo  [OK] ADB server shutdown confirmed.
)

echo.
echo  [DONE] Thank you for using Jigar Tools. Goodbye.
echo.
echo ========================================================
echo.
timeout /t 2 >nul
exit /b 0

:: ---- ERROR HANDLERS ------------------------------------
:PSError
echo.
echo [FATAL] PowerShell 5.1+ is required.
echo.
echo Please upgrade PowerShell:
echo https://docs.microsoft.com/en-us/powershell/scripting/install/installing-powershell-on-windows
echo.
pause
exit /b 1

:: ---- ADMIN RELAUNCH -----------------------------------
:Relaunch
echo [WARN] This tool requires Administrator privileges...
echo [WARN] Requesting God Mode elevation...
echo.
set "SELF_PATH=%~f0"
powershell -NoProfile -ExecutionPolicy Bypass -Command "Start-Process -FilePath 'cmd.exe' -ArgumentList ('/c ' + [char]34 + [char]34 + $env:SELF_PATH + [char]34 + [char]34) -Verb RunAs"
exit /b 0
