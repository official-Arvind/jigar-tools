@echo off
setlocal enabledelayedexpansion
:: ========================================================
::  JIGAR TOOLS - UNINSTALLER (v2.1.0)
::  Does the exact opposite of Jigar_Tools_Setup.bat:
::  1. Verifies / requests Administrator privileges
::  2. Removes tool dir from System PATH
::  3. Deletes the Desktop shortcut
::  4. Stops ADB server
::  5. Optionally wipes Logs, settings, .version, ignore list
::  6. Optionally wipes backup folders (with root safety guard)
::  7. Self-deletes the Jigar Tools install folder
:: ========================================================

:: ---- 1. ADMIN ELEVATION CHECK -------------------------
net session >nul 2>&1
if %errorLevel% neq 0 goto :Relaunch

:: ---- 2. LOCK PATHS ------------------------------------
cd /d "%~dp0"
set "TOOLS_DIR=%CD%"

:: Detect real Desktop (handles OneDrive redirection)
set "REAL_DESKTOP="
for /f "usebackq delims=" %%I in (`powershell -NoProfile -Command "[Environment]::GetFolderPath('Desktop')"`) do set "REAL_DESKTOP=%%I"
set "SHORTCUT=%REAL_DESKTOP%\Jigar Tools.lnk"

:: Read backup location from settings.json if it exists
set "BACKUPS_DIR="
if exist "%TOOLS_DIR%\settings.json" (
    for /f "usebackq delims=" %%B in (`powershell -NoProfile -Command "try { $s = [System.IO.File]::ReadAllText((Join-Path $env:TOOLS_DIR 'settings.json'), [System.Text.Encoding]::UTF8) | ConvertFrom-Json; if ($s.LastBackupLocation) { $s.LastBackupLocation } } catch {}"`) do set "BACKUPS_DIR=%%B"
)
:: Fallback: check common backup location on Desktop
if not defined BACKUPS_DIR (
    if exist "%REAL_DESKTOP%\BACKUPS" set "BACKUPS_DIR=%REAL_DESKTOP%\BACKUPS"
)

cls
echo.
echo  ============================================================
echo      JIGAR TOOLS  ^|  UNINSTALLER v2.1.0
echo  ============================================================
echo.
echo   This will PERMANENTLY remove Jigar Tools from your system.
echo   Your backup data choices will be asked separately.
echo.
echo  ============================================================
echo.
set "CONFIRM="
set /p CONFIRM=" Are you sure you want to continue? [Y/N]: "
if /i not "!CONFIRM!"=="Y" (
    echo.
    echo  [CANCELLED] No changes were made.
    echo.
    pause
    exit /b 0
)

echo.
echo  ============================================================
echo   STEP 1 ^|  Removing from System PATH
echo  ============================================================
echo.

powershell -NoProfile -ExecutionPolicy Bypass -Command ^
    "$dir = $env:TOOLS_DIR.TrimEnd('\');" ^
    "$scope = 'Machine';" ^
    "$cur = [Environment]::GetEnvironmentVariable('Path', $scope);" ^
    "if (-not $cur) { Write-Host '  [SKIP] System PATH is empty.' -ForegroundColor DarkGray; exit 0 };" ^
    "$parts = @($cur -split ';' | Where-Object { $_.Trim() -ne '' });" ^
    "$kept = @($parts | Where-Object { $_.Trim().TrimEnd('\') -ine $dir });" ^
    "if ($kept.Count -ne $parts.Count) {" ^
    "  [Environment]::SetEnvironmentVariable('Path', ($kept -join ';'), $scope);" ^
    "  Write-Host '  [DONE] Jigar Tools removed from System PATH.' -ForegroundColor Green" ^
    "} else {" ^
    "  Write-Host '  [SKIP] Jigar Tools was not in System PATH.' -ForegroundColor DarkGray" ^
    "}"

echo.
echo  ============================================================
echo   STEP 2 ^|  Deleting Desktop Shortcut
echo  ============================================================
echo.

if exist "%SHORTCUT%" (
    del /f /q "%SHORTCUT%"
    echo   [DONE] Shortcut deleted: %SHORTCUT%
) else (
    echo   [SKIP] Shortcut not found at: %SHORTCUT%
)

echo.
echo  ============================================================
echo   STEP 3 ^|  ADB Server Cleanup
echo  ============================================================
echo.

set "ADB_EXE=%TOOLS_DIR%\bin\adb.exe"
if exist "%ADB_EXE%" (
    "%ADB_EXE%" kill-server >nul 2>&1
    echo   [DONE] ADB server stopped.
) else (
    where adb >nul 2>&1
    if !errorLevel! equ 0 (
        adb kill-server >nul 2>&1
        echo   [DONE] ADB server stopped (system ADB^).
    ) else (
        echo   [SKIP] ADB not found, nothing to stop.
    )
)

echo.
echo  ============================================================
echo   STEP 4 ^|  Logs, Config, and Settings
echo  ============================================================
echo.

set "HAS_LOCAL=0"
if exist "%TOOLS_DIR%\Logs"                      (echo     Logs\                      - operation transcripts  & set "HAS_LOCAL=1")
if exist "%TOOLS_DIR%\settings.json"             (echo     settings.json              - saved preferences      & set "HAS_LOCAL=1")
if exist "%TOOLS_DIR%\.version"                  (echo     .version                   - version tracking file  & set "HAS_LOCAL=1")
if exist "%TOOLS_DIR%\directory-ignore-list.ini" (echo     directory-ignore-list.ini  - custom ignore rules    & set "HAS_LOCAL=1")

if "%HAS_LOCAL%"=="0" (
    echo   [INFO] No logs or settings found.
) else (
    echo.
    set "DEL_LOCAL="
    set /p DEL_LOCAL=" Delete logs and settings? [Y/N]: "
    if /i "!DEL_LOCAL!"=="Y" (
        echo.
        if exist "%TOOLS_DIR%\Logs"                      ( rd /s /q "%TOOLS_DIR%\Logs"                      & echo   [DONE] Logs\ deleted. )
        if exist "%TOOLS_DIR%\settings.json"             ( del /f /q "%TOOLS_DIR%\settings.json"             & echo   [DONE] settings.json deleted. )
        if exist "%TOOLS_DIR%\.version"                  ( del /f /q "%TOOLS_DIR%\.version"                  & echo   [DONE] .version deleted. )
        if exist "%TOOLS_DIR%\directory-ignore-list.ini" ( del /f /q "%TOOLS_DIR%\directory-ignore-list.ini" & echo   [DONE] directory-ignore-list.ini deleted. )
    ) else (
        echo.
        echo   [SKIP] Logs and settings preserved.
    )
)

echo.
echo  ============================================================
echo   STEP 5 ^|  Android Backup Data
echo  ============================================================
echo.

:: Show any inline backup folders (legacy DeviceName_YYYY-MM-DD pattern)
set "HAS_INLINE=0"
for /d %%D in ("%TOOLS_DIR%\*_????-??-??_*") do (
    echo     %%~nxD\  - backup snapshot (inside install folder^)
    set "HAS_INLINE=1"
)
if exist "%TOOLS_DIR%\Smart_Backup" (
    echo     Smart_Backup\  - legacy backup data (inside install folder^)
    set "HAS_INLINE=1"
)

:: Safety check: never offer to recursively delete a drive root or system/user root folder
set "EXT_SAFE=0"
if defined BACKUPS_DIR (
    if exist "%BACKUPS_DIR%" (
        for /f "usebackq delims=" %%S in (`powershell -NoProfile -Command "$p = $env:BACKUPS_DIR.TrimEnd('\'); $unsafe = @('', $env:SystemDrive.TrimEnd('\'), $env:USERPROFILE.TrimEnd('\'), $env:REAL_DESKTOP.TrimEnd('\'), [Environment]::GetFolderPath('MyDocuments').TrimEnd('\')); if ($p -match '^[A-Za-z]:$' -or $unsafe -contains $p) { 'UNSAFE' } else { 'SAFE' }"`) do (
            if "%%S"=="SAFE" set "EXT_SAFE=1"
        )
        if "!EXT_SAFE!"=="1" (
            echo     %BACKUPS_DIR%
            echo     ^--- Your Android backup snapshots (EXTERNAL BACKUPS FOLDER^)
            set "HAS_INLINE=1"
        ) else (
            echo   [WARN] Refusing automatic deletion of protected/root path: %BACKUPS_DIR%
            echo          Please remove any backup subfolders manually if desired.
        )
    )
)

if "!HAS_INLINE!"=="0" (
    echo   [INFO] No removable backup data found.
    goto :SelfDelete
)

echo.
echo  ============================================================
echo   WARNING: Deleting backups is PERMANENT and UNRECOVERABLE!
echo  ============================================================
echo.

set "HAS_ASKABLE=0"
for /d %%D in ("%TOOLS_DIR%\*_????-??-??_*") do set "HAS_ASKABLE=1"
if exist "%TOOLS_DIR%\Smart_Backup" set "HAS_ASKABLE=1"

if "%HAS_ASKABLE%"=="1" (
    set "DEL_INLINE="
    set /p DEL_INLINE=" Delete backup snapshots inside the install folder? [Y/N]: "
    if /i "!DEL_INLINE!"=="Y" (
        echo.
        for /d %%D in ("%TOOLS_DIR%\*_????-??-??_*") do (
            rd /s /q "%%D"
            echo   [DONE] %%~nxD\ deleted.
        )
        if exist "%TOOLS_DIR%\Smart_Backup" (
            rd /s /q "%TOOLS_DIR%\Smart_Backup"
            echo   [DONE] Smart_Backup\ deleted.
        )
    ) else (
        echo   [SKIP] Inline backup snapshots preserved.
    )
)

if "!EXT_SAFE!"=="1" (
    echo.
    echo   External backups folder found at:
    echo   %BACKUPS_DIR%
    echo.
    set "DEL_EXT="
    set /p DEL_EXT=" Delete this backups folder (all snapshots inside)? [Y/N]: "
    if /i "!DEL_EXT!"=="Y" (
        echo.
        echo   Deleting %BACKUPS_DIR% ...
        rd /s /q "%BACKUPS_DIR%"
        echo   [DONE] Backups folder deleted.
    ) else (
        echo   [SKIP] Backups folder preserved at: %BACKUPS_DIR%
    )
)

:SelfDelete
echo.
echo  ============================================================
echo   STEP 6 ^|  Self-Delete Install Folder
echo  ============================================================
echo.
echo   Install folder: %TOOLS_DIR%
echo.
set "SELF_SAFE=0"
for /f "usebackq delims=" %%S in (`powershell -NoProfile -Command "$p = $env:TOOLS_DIR.TrimEnd('\'); $unsafe = @('', $env:SystemDrive.TrimEnd('\'), $env:USERPROFILE.TrimEnd('\'), $env:REAL_DESKTOP.TrimEnd('\')); if ($p -match '^[A-Za-z]:$' -or $unsafe -contains $p) { 'UNSAFE' } else { 'SAFE' }"`) do (
    if "%%S"=="SAFE" set "SELF_SAFE=1"
)
if "!SELF_SAFE!"=="0" (
    echo   [WARN] Refusing automatic self-deletion of protected/root path.
    goto :Done
)

set "DEL_SELF="
set /p DEL_SELF=" Delete the entire Jigar Tools install folder? [Y/N]: "
if /i "!DEL_SELF!"=="Y" (
    echo.
    echo   [INFO] Scheduling self-deletion and exiting...
    echo.
    echo  ============================================================
    echo.
    echo   [SUCCESS]  Jigar Tools has been completely removed.
    echo              The install folder will be deleted now.
    echo.
    echo  ============================================================
    echo.
    :: Use a temporary payload in %TEMP% and leave %TOOLS_DIR% so Windows unlocks it
    (
        echo @echo off
        echo ping 127.0.0.1 -n 3 ^>nul
        echo rd /s /q "%TOOLS_DIR%"
        echo del /f /q "%%~f0"
    ) > "%TEMP%\jigar_cleanup.bat"

    cd /d "%TEMP%"
    start "" /b "%TEMP%\jigar_cleanup.bat"
    exit /b 0
) else (
    echo.
    echo   [SKIP] Install folder preserved. You can delete it manually.
)

:Done
echo.
echo  ============================================================
echo.
echo   [SUCCESS]  Jigar Tools has been cleanly uninstalled.
echo.
echo  ============================================================
echo.
pause
exit /b 0

:: ---- ADMIN RELAUNCH -----------------------------------
:Relaunch
echo.
echo  [WARN] Administrator privileges required for PATH modification.
echo  [WARN] Requesting elevation...
echo.
set "SELF_PATH=%~f0"
powershell -NoProfile -ExecutionPolicy Bypass -Command "Start-Process -FilePath 'cmd.exe' -ArgumentList ('/c ' + [char]34 + [char]34 + $env:SELF_PATH + [char]34 + [char]34) -Verb RunAs"
exit /b 0
