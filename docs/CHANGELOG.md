<div align="center">

<img src="https://capsule-render.vercel.app/api?type=waving&color=0:0f0c29,50:302b63,100:24243e&height=200&section=header&text=Changelog&fontSize=60&fontColor=ffffff&fontAlignY=38&desc=Every%20update.%20Every%20improvement.%20Every%20commit.&descAlignY=58&descSize=20&animation=fadeIn" width="100%"/>

<br/>

[![Typing SVG](https://readme-typing-svg.herokuapp.com?font=JetBrains+Mono&weight=700&size=18&duration=2500&pause=800&color=7B61FF&center=true&vCenter=true&width=650&lines=The+Evolution+of+God+Mode;Constant+improvements+and+refinements;Pushing+the+limits+of+what's+possible)](https://github.com/official-Arvind/jigar-tools)

<br/>

<a href="https://github.com/official-Arvind/jigar-tools/releases/latest">
  <img src="https://img.shields.io/github/v/release/official-Arvind/jigar-tools?style=for-the-badge&logo=github&logoColor=white&color=7B61FF&label=Latest%20Release" alt="Latest Release"/>
</a>
</div>

---

## <img src="https://img.shields.io/badge/v2.1.0-Latest-00FF9D?style=for-the-badge" align="left" alt="v2.1.0"/> &nbsp; The Polished Release (Full Audit &amp; Hardening)
<br>

**Release Date**: December 29, 2026

### Critical Fixes
- **Auto-Updater Root Detection** — Fixed a critical bug in `Jigar_Tools_Setup.bat` where extracting a release ZIP with a top-level `docs/` folder caused the updater to copy only `docs/` instead of updating the scripts. The updater now locates the folder containing `Jigar_Tools_Setup.bat`, works with both flat and single-folder archives, and preserves `bin\` along with user configs.
- **Auto-Updater Folder Stability &amp; Defaults** — Stopped renaming the user's install folder on update (preserving System `PATH`, Desktop shortcuts, and git checkouts), replaced the stale `v40.0` fallback version with `v2.1.0`, enforced TLS 1.2 + GitHub `User-Agent`, filtered out draft releases, separated `prerelease` vs stable channels accurately, fixed numeric menu input validation, and fixed the batch `0>` redirect hazard by writing BOM-free UTF-8 `.version`.
- **Batched `mkdir` CRLF Bug (Restore)** — `JigarSmartRestore.ps1` now writes `jgr_dirs.txt` with LF-only BOM-free UTF-8 (and strips `\r` defensively on Android), stopping Android `read -r` from creating directories with trailing carriage returns. Parent directories are also created top-down so newly created `/data/media/0` folders receive `1023:1023` (`media_rw`) ownership.
- **Bulletproof ADB &amp; `su -c` Escaping** — Added proper Windows `CommandLineToArgvW` quoting (`ConvertTo-JgrWinArg`) and POSIX single-quote escaping (`ConvertTo-JgrPosixSingleQuoted`) in both engines, eliminating broken Stage 3 transfers on paths containing spaces, `'`, `"`, `$`, backticks, or backslashes. Native `adb root` devices no longer invoke `su -c` unnecessarily.
- **Deadlock-Free Process Runner** — Replaced synchronous `WaitForExit()` calls after stream redirection with async stderr draining and guaranteed `Process.Dispose()` cleanup across all 20 parallel runspaces.
- **Restore Safety &amp; Ownership** — Clicking **Restore Selected** with 0 checked items in INCLUDE mode now safely cancels instead of silently restoring everything. Added `chown 1023:1023` and `chmod 664` after Stage 2 `mv` under native ADB root, cleaned up failed partial temp files, enabled `subst` virtual drive `MAX_PATH` protection during restore, sorted snapshots newest-first by `LastWriteTime`, and guarded drive-root `Split-Path`.
- **Null/Array ADB Output &amp; Filename Integrity** — Fixed `$rawModel.Trim()` null/array crashes in both scripts, replaced `.Trim()` with `.TrimEnd("`r")` during storage scans to preserve trailing spaces in Android filenames, added automatic `/data/media/0` → `/storage/emulated/0` scan fallback, and unified Windows path sanitization (invalid chars, trailing dots/spaces, control chars, reserved device names).
- **HTML Ledger XSS &amp; Size Fixes** — Escaped all dynamic values in `Backup_Log.html` and `Restore_Log.html`, escaped `</` in embedded JSON, added `TB` support and comma stripping in `parseSize()`, capped embedded per-session logs at 5,000 entries for browser responsiveness, and switched to BOM-free UTF-8 output.
- **WinForms TreeView Clipping Fix** — Fixed the right-side Confirm/Restore buttons clipping off the right edge of the initial window and overlapping left buttons at minimum width; added `logo.ico` window icon and `BeginUpdate`/`EndUpdate` around Expand/Collapse All.
- **Lifecycle, `subst`, &amp; CRLF Hygiene** — Fixed literal double-quote passing to `subst`, switched orphan cleanup from wildcard `-like` to case-insensitive prefix matching, added `try/catch/finally` + `do..while($false)` guards so `RunspacePool`, `CancelKeyPress`, virtual drives, and transcripts always close cleanly, moved failed-file lists &gt;15 into `Logs\FailedSync_*.txt` / `FailedRestore_*.txt`, changed Stage 3 temp permissions from `chmod 777` to `chmod 644`, and normalized `.ps1`/`.bat` files to Windows CRLF with ASCII comments.

### Launcher, Uninstaller &amp; Workflow Fixes
- **Setup &amp; Device Status** — Quoted paths in UAC Admin relaunch (fixes spaces in path), switched System `PATH` registration to exact segment matching, fixed literal `-^>` carets in Device Status output, added Android version + root status readout, added an explicit warning that ColorOS/Oppo/OnePlus/Realme's `/sdcard/Android/data/` backup folder is excluded by default, cleared stale `%choice%` on empty Enter, and fixed mojibake comment encoding.
- **Uninstaller Safety** — Quoted UAC Admin relaunch, added protected/drive-root safety guards before deleting external backup or install folders, switched working directory to `%TEMP%` prior to self-delete so Windows unlocks the folder, cleared stale prompt variables, and included `directory-ignore-list.ini` in optional config cleanup.
- **Release Workflow (`.github/workflows/release.yml`)** — Fixed `make_latest` so pre-releases are no longer marked Latest, prevented workflow script injection via `env:` variables, fixed tag sorting (`--sort=-creatordate` + `grep -Fxv`), switched commit log parsing to `%x1f`, added required-file validation, and wrapped release ZIPs inside a single `Jigar_Tools_<version>/` top-level folder for backwards compatibility with older updaters.

### Website &amp; Documentation Fixes
- **Android Page Overhaul (`docs/android/`)** — Fixed 404 script path (`../app.js`), broken duplicate `<div class="stat-item">`, PC-script leftover copy, duplicate SVG icon, canonical/OG/JSON-LD metadata, and mismatched APK links.
- **Shared Frontend (`docs/app.js`, `docs/style.css`)** — Guarded PC terminal simulation (`data-terminal-sim="pc"`) and stat counter (`data-count-to`) so they no longer overwrite the Android page, added accessible click/touch/Escape dropdown handling, fixed invalid CSS (`group: true`), defined missing `.t-magenta`, improved contrast and `:focus-visible` rings, and fixed mobile dropdown alignment.
- **Donate Page (`docs/donate.html`)** — Removed duplicate inline scroll/hamburger listeners that broke the mobile menu, fixed `am=0` custom UPI links, synced fallback chip selection, fixed copy-button fallback UI and timer races.
- **Assets &amp; Accuracy** — Converted `docs/logo.png` from JPEG data to a real optimized 512×512 PNG, rebuilt `logo.ico` with multi-resolution layers (16–256px), corrected all license references from MIT to **FriendlySource License v1.0**, removed leftover `androidpage.mhtml` and duplicate root `changelog.md`, updated `docs/sitemap.xml`, and fixed broken `file:///` links in this changelog.

---

## <img src="https://img.shields.io/badge/Beta_V2.0.1-Pre--release-00FF9D?style=for-the-badge" align="left" alt="Beta V2.0.1"/> &nbsp; The Beta Evolution (Auto-Updater &amp; Bug Fixes)
<br>

**Release Date**: July 11, 2026

### 🚀 Major Features
- **In-App Auto-Updater** — The master control center (`Jigar_Tools_Setup.bat`) now features a fully integrated GitHub release fetcher. Switch between STABLE and BETA channels seamlessly, download updates directly inside the terminal, and relaunch automatically while preserving all user configurations.
- **Universal App Backup Helper** — Added a brand new dynamic helper tool inside the `[3] DEVICE STATUS` menu. It detects your connected smartphone brand (Xiaomi, Oppo, OnePlus, Vivo, Huawei, Samsung, etc.) and provides brand-specific on-screen instructions for triggering a system-level local app backup before running the Titan engine.

### 🐛 Engine Fixes & Polish
- **Batch Syntax Parsing** — Fixed multiple crashing bugs in the new Auto-Updater where the Windows Batch parser choked on unquoted pipe (`|`) characters.
- **Path Normalization Sync** — Restores no longer falsely detect mismatches and push duplicates for files containing Windows-incompatible characters (`<, >, :, ", |, ?, *`).
- **Root Fallback Escaping Bug** — Resolved silent copy failures in the Stage 3 root fallback by fixing double-quote escaping inside POSIX single quotes.
- **ADB Push Syntax** — Removed an accidental trailing semicolon that broke the Stage 2 temporary push fallback in the Restore engine.
- **Root File Permissions** — Restored files pushed via native ADB root (Attempt 1) now explicitly run `chown 1023:1023` and `chmod 664`, ensuring the MediaStore and local apps can read them.
- **Batched Directory Escaping** — The restore engine now correctly escapes loop variables (`"$d"`) in the batched `mkdir` Android shell command to accurately recreate deep directory structures.
- **False-Positive Abort Sequences** — Minor suppressed warnings (like failing to unmount an already unmounted virtual drive) no longer artificially increment the `$error.Count` and trigger abort protocols on a 100% successful run.

---

## <img src="https://img.shields.io/badge/v2.0_Gold_Edition-Archived-FFD700?style=for-the-badge" align="left" alt="v2.0 Gold Edition"/> &nbsp; God Mode Unlocked (20x Titan Upgrade)
<br>

**Release Date**: June 13, 2026

### 🚀 Major Milestones & Architecture Refactor
- **20x Parallel Titan Engine** — Upgraded both [JigarSmartSync.ps1](../JigarSmartSync.ps1) and [JigarSmartRestore.ps1](../JigarSmartRestore.ps1) to use exactly 20 concurrent ADB runspaces (threads), maximizing USB bandwidth and multi-core utilization.
- **32-Bit Arithmetic Overflow Fix** — Fixed a critical `Int32` overflow bug where total bytes exceeding 2.14 GB crashed the Titan Engine counters. Enforced strict `[long]` casting for true infinite capacity.
- **Batched Pre-Allocation Engine** — Neutralized the 50ms per-folder ADB startup bottleneck. The Titan Restore engine now uses a single batched script injection to instantly recreate directory structures on the phone, speeding up restore initializations by up to 100x.
- **Single-Quote Path Trap Defeated** — Files with single quotes (e.g., `Don't Let Me Down.mp3`) no longer terminate the `su -c` fallback shell string. Robust escaping inside native `$env` variables handles even the most hostile paths smoothly.
- **Ghost Loop Exterminated** — Fixed a critical parse-time expansion bug where local PowerShell variables incorrectly evaluated to empty strings instead of sending the literal variable to the Android shell during pre-allocation.
- **Thread-Safe Logging (`err.txt`)** — Resolved a persistent concurrency bug where parallel runspaces occasionally crashed each other via `IOException` when writing to the error log simultaneously. A strict `Monitor.Enter()` thread-lock is now globally enforced.
- **Rich Progress Bar Metrics** — Displays real-time download status, size progress (e.g. `12.50 MB / 4.20 GB`), and average transfer speed in MB/s directly in the PowerShell progress bar.
- **Robust Phone Scanning Fix** — Replaced the buggy Toybox `find -exec stat` command (which silently truncated after 4k-6k files) with a reliable `print0 | xargs` pipeline, and made the traditional `exec` method the fallback.
- **Media Scanner Intent Broadcast** — The Restore Engine now automatically triggers the `android.intent.action.MEDIA_SCANNER_SCAN_FILE` intent for restored files so they instantly appear in your Android Gallery.
- **Non-Interactive Automation** — Added the `-NonInteractive` flag to the scripts to bypass all interactive prompts (saved backup location and exclude selection menu) for headless executions.
- **UTF-8 Output Encoding** — Hardened standard output streams of scripts to force UTF-8 to prevent emoji-named folders (e.g. `❤️❤️`) from being corrupted into `????` on Windows filesystems.
- **The Titan Fallback Engine** — Fully rewritten 3-stage fallback system unconditionally bypasses ADB virtual drive write errors across non-rooted devices, Magisk, KernelSU, and APatch.
- **HTML Ledger Verified** — Hardened JSON serialization ensures bulletproof, uncorruptable log generation regardless of folder/file names.
- **Unified Codebase** — Synchronized robust Titan architecture between both Sync and Restore tools.

---

## <img src="https://img.shields.io/badge/v39.1-blue?style=for-the-badge" align="left" alt="v39.1"/> &nbsp; Interactive Selection Engine
<br>

> **Focus: Granular Runtime Control**

- ✨ **TreeView EXCLUDE Menu (Sync)** — Dark-themed WinForms TreeView GUI with lazy node loading. After the Android scan, users can cherry-pick exact folders, subfolders, or individual files to exclude from the backup. All items start unchecked (back up everything by default).
- ✨ **TreeView INCLUDE Menu (Restore)** — Green-themed mirror for the restore flow. Users explicitly select which folders/files to push back to the phone. Items default to unchecked so accidental full-restores are prevented.
- 🧠 **Most-Specific-Ancestor Filter** — If `DCIM` is checked but `DCIM/Camera` is later unchecked, the more-specific node wins. Partial selections work correctly at every nesting depth.
- ⚡ **Lazy Loading** — Root and second-level nodes load instantly; deeper levels populate only when the user expands a folder. Handles 50 000+ file trees without freezing.
- 🔄 **Propagation** — Checking a parent checks all loaded and subsequently-loaded children. Unchecking a child overrides the parent via the most-specific-ancestor rule.
- 📊 **Live Status Bar** — Real-time item count updates as selections change.
- 🛠️ **Toolbar Buttons** — `✓ Select All`, `✗ Clear All`, `⊞ Expand All`, `⊟ Collapse`, `▶ Proceed`, `Skip (Backup All / Restore All)`.

---

## <img src="https://img.shields.io/badge/v39.0-God%20Mode%20System%20Upgrade-blue?style=for-the-badge" align="left" alt="v39.0"/> &nbsp; God Mode System Upgrade
<br>

> **Focus: Automation, Memory, Safety**

- 📁 **Dynamic Folder Naming** — Backup destinations are now named `DeviceName_YYYY-MM-DD_HH-mm-ss` using `getprop ro.product.model` via ADB.
- 💾 **Location Memory** — `settings.json` saves the last chosen base backup path. On next run: `"Use previous location? [Y/N]"` skips the FolderBrowserDialog.
- 📝 **Persistent Logging** — `Start-Transcript` / `Stop-Transcript` writes every session to `Logs\SyncLog_*.txt`, `RestoreLog_*.txt`. All `Write-Host` output captured; `Write-Progress` bars excluded by design.
- 🔢 **Smart Restore Menu** — Restore script reads the saved base location, lists all backup snapshots newest-first with colour coding, and presents a numbered console menu. Last option always opens FolderBrowserDialog.
- ⛔ **Graceful Ctrl+C** — `[System.Console]::add_CancelKeyPress` sets a global abort flag instead of killing the process. Pull/push loops drain cleanly, then `adb shell "rm /data/local/tmp/jgr_*"` cleans temp files.

---

## <img src="https://img.shields.io/badge/v5.0-Launcher%20God%20Mode%20Upgrade-blue?style=for-the-badge" align="left" alt="v5.0"/> &nbsp; Launcher God Mode Upgrade
<br>

> **Focus: Maintenance & Reliability**

- 🔄 **Auto-Updater (Option 5)** — Hits `api.github.com/repos/official-Arvind/jigar-tools/releases/latest`, compares against local `.version` file, downloads and extracts the release ZIP, copies new files while preserving `settings.json`, `Logs\`, and `directory-ignore-list.ini`, then relaunches automatically.
- 🔌 **ADB Daemon Shutdown (Option 6)** — Clean exit: `adb kill-server` → `tasklist` verification → force-kill if needed → "ADB server shutdown confirmed" message. Only triggers on intentional menu exit.
- 🗑️ **Uninstaller** — New `Jigar_Tools_Uninstall.bat`: UAC elevation, precise PATH segment removal, shortcut deletion, ADB stop, and optional wipe of `Logs\`, all `DeviceName_*` backup folders, `Smart_Backup\`, and `settings.json`.
- 📌 **Version Tracking** — `.version` file written on first setup and updated on each auto-update.

---

## <img src="https://img.shields.io/badge/v38.2-Absolute%20Velocity%20(Titan%20Engine)-blue?style=for-the-badge" align="left" alt="v38.2"/> &nbsp; Absolute Velocity (Titan Engine)
<br>

> **Focus: Maximum Transfer Speed & Reliability**

- 🚀 **12x Parallel Threads** — RunspacePool with 12 concurrent ADB sessions for both pull and push.
- 🛡️ **3-Stage Fallback** — Standard pull → PC-side temp pull → Root Global Mount (APatch/Magisk). Unconditionally defeats all known ADB path bugs.
- 🛣️ **Smart Virtual Drive Routing** — `subst` maps backup folder to unused drive letter to defeat MAX_PATH; root files bypass the virtual drive to avoid `Z:\` ADB bugs.
- 🌍 **APatch Global Mount** — Resolves `/sdcard` in root namespace for fully-rooted devices.
- 🔎 **Quantum Indexing** — Single `find . -type f -exec stat -c '%s|%n'` shell command maps entire storage in one ADB call.
- 🔄 **Delta Sync** — Compares file sizes; only queues new or modified files.

---

## <img src="https://img.shields.io/badge/v4.1-Bulletproof%20Update-blue?style=for-the-badge" align="left" alt="v4.1"/> &nbsp; Bulletproof Update
<br>

> **Focus: Stability & Path Handling**

- 🛡️ **Iron-Shield Quoting** — Triple-quote shielding fixed the "space in path" bug. Folders like `Jee Papers` now back up flawlessly.
- 📊 **Dynamic Size Audit** — Engine calculates exact size of only selected folders before starting.
- ✅ **Native Verification** — Replaced legacy CMD pipes with native PowerShell `Measure-Object` logic.
- 📝 **Unified Naming** — `fullbackup.ps1` → `JigarSmartSync.ps1`; `ADB_SmartRestore.ps1` → `JigarSmartRestore.ps1`.

---

## <img src="https://img.shields.io/badge/v4.0-Unified%20Master%20Launcher-blue?style=for-the-badge" align="left" alt="v4.0"/> &nbsp; Unified Master Launcher
<br>

- ⚙️ Combined setup, system audit, and tool menu into `Jigar_Tools_Setup.bat`.
- 🚇 Persistent Admin tunnel via PowerShell `-NoExit` relaunch.
- 🖥️ True Desktop discovery — auto-detects real Desktop path (handles OneDrive).
- 🪷 Digital Lotus branding with `logo.ico`.

---

## <img src="https://img.shields.io/badge/v0.4-Nitro%20&%20Path%20Refinement-blue?style=for-the-badge" align="left" alt="v0.4"/> &nbsp; Nitro & Path Refinement
<br>

- 📂 Absolute pathing (v18.3) — eliminated redundant folder clones in archives.
- 🏎️ Nitro Streaming — optimised ADB binary pipes for maximum transfer speed.
- ⚙️ Machine-level PATH — automated permanent registration to Windows environment.

---

## <img src="https://img.shields.io/badge/v0.2-No--Mercy%20Restore-blue?style=for-the-badge" align="left" alt="v0.2"/> &nbsp; No-Mercy Restore
<br>

- 🔬 100% Integrity Audit (v2.1) — removed sampling; every byte verified.
- 📦 Hybrid APK support — dedicated mapping for user-installed APKs.
- 🧠 Smart Overwrite — restorer skips identical files to save time.

---

## <img src="https://img.shields.io/badge/v0.1-Foundation-22c55e?style=for-the-badge" align="left" alt="v0.1"/> &nbsp; Foundation
<br>

- 💻 PS 5.1 native logic — manually scrubbed for Windows 10/11 compatibility.
- 🏗️ Core backup and restore pipeline established.

---

<div align="center">

<br/>

<img src="https://capsule-render.vercel.app/api?type=waving&color=0:24243e,50:302b63,100:0f0c29&height=120&section=footer&text=Built%20version%20by%20version,%20with%20raw%20energy&fontSize=16&fontColor=ffffff&fontAlignY=65&animation=fadeIn" width="100%"/>

**© 2026 Arvind Ji · [GitHub](https://github.com/official-Arvind) · [Official Repo](https://github.com/official-Arvind/jigar-tools)**

</div>

