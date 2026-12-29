<div align="center">

<a href="https://github.com/official-Arvind/jigar-tools">
  <img src="https://capsule-render.vercel.app/api?type=waving&color=0:0f0c29,50:302b63,100:24243e&height=220&section=header&text=Jigar%20Tools&fontSize=72&fontColor=ffffff&fontAlignY=38&desc=God%20Mode%20Android%20Suite&descAlignY=58&descSize=22&animation=fadeIn" width="100%"/>
</a>

<br/>

[![Typing SVG](https://readme-typing-svg.herokuapp.com?font=JetBrains+Mono&weight=700&size=22&duration=3000&pause=800&color=7B61FF&center=true&vCenter=true&multiline=false&width=700&lines=20x+Parallel+Titan+Engine+%E2%9A%A1;Interactive+TreeView+Selection+%F0%9F%8C%B2;Auto-Updater+from+GitHub+%F0%9F%94%84;Clean+Exit+%E2%80%94+No+Memory+Leaks+%F0%9F%94%8C;Built+by+Arvind+Ji+%F0%9F%9A%80)](https://github.com/official-Arvind/jigar-tools)

<br/>

<a href="https://github.com/official-Arvind/jigar-tools/releases/latest">
  <img src="https://img.shields.io/github/v/release/official-Arvind/jigar-tools?style=for-the-badge&logo=github&logoColor=white&label=Latest%20Release&color=00FF9D" alt="Latest Release"/>
</a>
&nbsp;
<a href="https://official-arvind.github.io/jigar-tools/">
  <img src="https://img.shields.io/badge/Website-Live-7B61FF?style=for-the-badge&logo=googlechrome&logoColor=white" alt="Website"/>
</a>
&nbsp;
<a href="https://github.com/official-Arvind/jigar-tools/stargazers">
  <img src="https://img.shields.io/github/stars/official-Arvind/jigar-tools?style=for-the-badge&logo=starship&logoColor=white&color=f7c948" alt="Stars"/>
</a>
&nbsp;
<a href="https://github.com/official-Arvind/jigar-tools/graphs/contributors">
  <img src="https://img.shields.io/github/contributors/official-Arvind/jigar-tools?style=for-the-badge&logo=handshake&logoColor=white&color=22c55e" alt="Contributors"/>
</a>
&nbsp;
<a href="LICENSE.md">
  <img src="https://img.shields.io/badge/License-FriendlySource_v1.0-orange?style=for-the-badge&logo=opensourceinitiative&logoColor=white" alt="License"/>
</a>

<br/><br/>

> **An aggressive, high-performance Android backup & restore suite for Windows.**
> Engineered for power users who refuse to wait. Free forever.

<br/>
<a href="#-getting-started">
  <img src="https://img.shields.io/badge/Deploy_God_Mode-0f0c29?style=for-the-badge&logo=rocket&logoColor=white" alt="Deploy God Mode" />
</a>

</div>

---

<div align="center">
  <img src="https://capsule-render.vercel.app/api?type=rect&color=gradient&customColorList=12,20,28&height=4&section=header" width="100%"/>
</div>

## 🛡️ Stability Policy (v2.1.0 — Polished Edition)

> [!IMPORTANT]
> **Jigar Tools v2.1.0** consolidates the v2.0 Gold Engine, the Beta V2.0.1 Auto-Updater & Universal App Backup Helper, and a full project-wide bug/security/encoding audit into one rock-solid release.
> Future updates focus strictly on:
> - Android OS level storage updates affecting ADB access
> - ADB protocol or Windows compatibility regressions
> - Critical bugs, reliability fixes, or security issues

*This ensures maximum stability for your most critical data.*

---

<div align="center">
<img src="https://capsule-render.vercel.app/api?type=rect&color=gradient&customColorList=12,20,28&height=3&section=header" width="100%"/>
</div>

## ⚡ What Is This?

Jigar Tools is a **Windows-native toolkit** designed to sync your Android device to your PC over USB at maximum hardware velocity. It leverages a **20-thread parallel ADB architecture**, a hardened 3-stage fallback engine, smart virtual drive `MAX_PATH` protection, and a dark-themed WinForms GUI that grants surgical precision over what to back up or restore. No cloud dependencies. No subscriptions. Pure performance.

---

## 🗂️ The Arsenal

<table>
<tr>
<td width="50%" valign="top">

### 🚀 `JigarSmartSync.ps1`
**Titan Backup Engine**

- ⚡ **20x Parallel Threads** — Maximizes USB bandwidth safely using strict `[long]` counters (zero 32-bit `2.14 GB` overflow).
- 🔁 **3-Stage Fallback** — Direct pull → PC temp pull → root/su copy (properly quoted for spaces, `'`, `"`, `$`, and Unicode).
- 📁 **Dynamic Device Folder** — Creates/uses a sanitized backup folder named after the device model (e.g. `22101316G`).
- 💾 **Location Memory** — Automatically recalls your previous backup destination via `settings.json`.
- 🌲 **Interactive EXCLUDE Menu** — Exclude specific folders/files via a lazy-loaded TreeView GUI.
- 🔄 **Delta Sync** — Intelligently transfers only missing or modified files (consistent Windows path normalization).
- 📊 **HTML & Text Logging** — Safe XSS-escaped `Backup_Log.html` ledger plus full transcripts in `Logs\`.
- ⛔ **Graceful Abort** — Cleans up RunspacePool, virtual drive, and ADB temp files on `Ctrl+C`.

</td>
<td width="50%" valign="top">

### ⚡ `JigarSmartRestore.ps1`
**Titan Restore Engine**

- ⚡ **20x Parallel Threads** — High-speed restoration with LF-safe batched top-down `mkdir` pre-allocation & `media_rw` ownership.
- 🔁 **3-Stage Fallback** — Bulletproof injection into `/storage/emulated/0` or `/data/media/0` (root/non-root).
- 🛣️ **Smart Virtual Drive** — Maps backup snapshots via `subst` to defeat Windows `MAX_PATH` during restore too.
- 🗂️ **Smart Backup Picker** — Lists snapshots newest-first (by modified time) in a numbered console menu.
- 🌲 **Interactive INCLUDE Menu** — Surgically select exact files/folders (cancels safely if 0 items are checked).
- 🔄 **Delta Restore** — Bypasses identical files already present on the device.
- 📻 **MediaStore Re-Index** — Triggers `scan_volume` (`external_primary` / `external`) and media broadcast after restore.
- 📊 **HTML & Text Logging** — Safe XSS-escaped `Restore_Log.html` ledger plus full transcripts in `Logs\`.
- ⛔ **Graceful Abort** — Halts cleanly without leaving orphaned temp files or virtual drives.

</td>
</tr>
<tr>
<td width="50%" valign="top">

### ⚙️ `Jigar_Tools_Setup.bat`
**Master Control Center**

| Option | Action |
|---|---|
| `[1]` | JigarSync Backup (20x Threads) |
| `[2]` | Jigar Smart Restore (Full / Selective) |
| `[3]` | Device Status & App Backup Helper |
| `[4]` | Check for Updates (STABLE / BETA channels) |
| `[5]` | Exit (Kills ADB Server) |

</td>
<td width="50%" valign="top">

### 🗑️ `Jigar_Tools_Uninstall.bat`
**Clean System Uninstaller**

- Strips the tool directory from System `PATH` cleanly.
- Removes the Desktop shortcut cleanly.
- Halts the background ADB server daemon.
- Offers optional wipe of `Logs\`, `settings.json`, `.version`, and `directory-ignore-list.ini`.
- Offers optional wipe of backup folders (with protected/root folder safety guards).
- Cleanly self-deletes the install folder after releasing directory locks.

</td>
</tr>
</table>

---

## 🚀 Getting Started

### Step 1 — Download

Acquire the latest release ZIP from the **[Releases page](https://github.com/official-Arvind/jigar-tools/releases/latest)** and extract the folder anywhere on your PC.

### Step 2 — Initial Setup

```text
Right-click on Jigar_Tools_Setup.bat → Run as Administrator
```

The Master Control Center will automatically:
- ✅ Validate PowerShell 5.1+ compatibility.
- ✅ Register the tools directory in System `PATH` (exact segment matching).
- ✅ Generate a **"Jigar Tools"** shortcut on your Desktop (OneDrive-aware).
- ✅ Initialize the `.version` manifest (BOM-free UTF-8).
- ✅ Launch directly into the Master Control Menu.

*(Your `settings.json` is automatically created on your first Sync or Restore folder selection.)*

### Step 3 — Device Connection

```text
1.  Connect your Android device via USB.
2.  On the device → tap ALLOW for USB Debugging authorization.
3.  Set the USB connection mode to File Transfer (MTP).
4.  Keep the screen UNLOCKED throughout the operation.
```

### Step 4 — Engage

```text
[1] JigarSync Backup   →  Pull data: Phone to PC (20x Threads)
[2] Smart Restore      →  Push data: PC to Phone (20x Threads)
[3] Device Status      →  Connection, Android version, root check & App Backup guide
[4] Check for Updates  →  GitHub auto-updater (STABLE / BETA channels)
[5] Exit               →  Clean shutdown + ADB server termination
```

### Automation (Headless Mode)

Run either engine directly with `-NonInteractive` to skip the folder picker (uses `settings.json`) and skip the TreeView filter menu:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File .\JigarSmartSync.ps1 -NonInteractive
powershell -NoProfile -ExecutionPolicy Bypass -File .\JigarSmartRestore.ps1 -NonInteractive
```

---

## 🌲 Interactive Selection Menus

Both core scripts launch an **optional, dark-themed WinForms TreeView GUI** post-scan—granting granular control over your data before a single byte is transferred.

<table>
<tr>
<td width="50%" valign="top">

**🔴 Sync — EXCLUDE Interface**

- All nodes begin **unchecked** (Full Backup default).
- Check nodes to explicitly **skip** them.
- Checking a directory recursively skips its contents.
- Uncheck a nested child to rescue it from a skipped parent.
- Click **"Skip (Backup All)"** to bypass the menu and mirror everything.

</td>
<td width="50%" valign="top">

**🟢 Restore — INCLUDE Interface**

- All nodes begin **unchecked** (Zero Restore default).
- Check exact nodes you want **pushed back to the device**.
- Clicking **"Restore Selected"** with 0 checked items safely cancels without modifying your phone.
- Click **"Restore All (Skip)"** to bypass the menu and restore the entire snapshot.

</td>
</tr>
</table>

**Most-Specific-Ancestor Logic** — If `DCIM` is checked and `DCIM/Camera` is unchecked, the deeper choice wins at every nesting depth.

**Lazy Loading** — Subdirectories populate dynamically only upon expansion so even 50,000+ file trees open instantly.

---

## 🔄 Intelligent Auto-Updater

```text
[4] CHECK FOR UPDATES  →  Queries api.github.com/repos/official-Arvind/jigar-tools/releases

Update Sequence:
  1.  Reads local .version manifest (BOM-free UTF-8).
  2.  Lets you choose STABLE or BETA release channels (filters out drafts).
  3.  Downloads the release ZIP over TLS 1.2 with proper User-Agent header.
  4.  Locates the package root containing Jigar_Tools_Setup.bat safely.
  5.  Updates core scripts & assets in place (preserving PATH & Desktop shortcut).
  6.  PRESERVES: settings.json, Logs\, *.log, directory-ignore-list.ini, and bin\.
  7.  Updates .version and relaunches automatically.
```

---

## 🔧 Configuration Architecture

> Runtime files below are created automatically (except `directory-ignore-list.ini`, which you can create manually).

| Artifact | Created By | Function |
|---|---|---|
| `settings.json` | Sync / Restore | Persists your preferred base backup directory. |
| `.version` | Setup / Auto-Updater | Tracks the active release tag for the Auto-Updater. |
| `Logs\` | Sync / Restore | Archives full transcripts (`SyncLog_*.txt`, `RestoreLog_*.txt`) and error logs (`err.txt`). |
| `Backup_Log.html` / `Restore_Log.html` | Sync / Restore | Visual ledger saved inside your base backup folder (last 50 sessions). |
| `directory-ignore-list.ini` | User (optional) | Defines extra Android paths to skip during Sync and Restore. |

**Creating `directory-ignore-list.ini`** — Place it beside `JigarSmartSync.ps1`, one Android path per line:

```ini
# One path per line. Lines prefixed with # are ignored.
# (Note: /sdcard/Android/data and /sdcard/Android/obb are ignored automatically.)
/sdcard/Telegram           # Media re-downloaded natively by the app
/sdcard/DCIM/.thumbnails   # Disposable thumbnail cache
```

---

## ⚠️ Troubleshooting Protocol

<details>
<summary><b>🔴 "No device found" / Connection Failure</b></summary>
<br/>

- Verify physical USB connection integrity.
- Ensure **USB Debugging** is active: `Settings → Developer Options → USB Debugging`.
- Acknowledge the RSA fingerprint prompt on the device (tap **ALLOW**).
- Confirm the USB mode is set to **File Transfer** (MTP), not Charging Only.
- Attempt a different physical USB port or cable.
- Execute option `[5] Exit` to terminate the ADB daemon, then restart the toolkit.

</details>

<details>
<summary><b>🟡 Permission Denied / Read-Only Errors</b></summary>
<br/>

This is **expected behavior** for protected system directories. The Titan Engine logs these and continues without interruption. For deeper `/data/media/0` access, root your device via Magisk/KernelSU/APatch and enable a **Global Mount Namespace**; if `/data/media/0` returns empty, Jigar Tools automatically falls back to `/storage/emulated/0`.

</details>

<details>
<summary><b>🟡 Sub-Optimal Transfer Velocity</b></summary>
<br/>

- Use a **certified USB 3.0+ cable** (USB 2.0 caps around 25–35 MB/s).
- Connect directly to the motherboard; bypass unpowered USB hubs.
- Temporarily exclude your backup folder from **Windows Defender Real-Time Protection**.
- Disable battery saver modes on the Android device.
- Keep the device screen **active and unlocked**.

</details>

<details>
<summary><b>🟡 Operation Interrupted or Leftover Virtual Drive (Z:\)</b></summary>
<br/>

Simply **re-run the operation**. Delta Sync/Restore skips identical already-transferred files and resumes cleanly. If a force-closed window left a `Z:` drive mounted, run `subst Z: /D` in a terminal or re-launch Jigar Tools to auto-clean it.

</details>

<details>
<summary><b>🔵 PowerShell Execution Policy Restrictions</b></summary>
<br/>

Execute `Jigar_Tools_Setup.bat` as Administrator. It launches PowerShell with `-ExecutionPolicy Bypass` automatically.

</details>

---

## 📊 Real-World Throughput

| Connection Type | Typical Speed | Notes |
|---|---|---|
| USB 2.0 (budget cables/ports) | 25–35 MB/s | Hardware bus limit |
| USB 3.0+ (large media files) | 35–100+ MB/s | Depends on NAND flash & cable quality |
| Delta Sync / Restore | Seconds to ~2 min | Transfers only new/modified files |

*Real-world throughput depends on USB controller speed, cable spec, file sizes, phone NAND speed, and host PC disk I/O.*

---

## 📋 System Prerequisites

| Prerequisite | Specification |
|---|---|
| **Host OS** | Windows 10 / Windows 11 |
| **Environment** | PowerShell 5.1+ (built into Windows 10/11) |
| **ADB Binary** | Uses `bin\adb.exe`, detects system `adb` in `PATH`, or auto-downloads official Platform-Tools |
| **Device State** | USB Debugging authorized and active |
| **Root Access** | Optional — unlocks Stage 3 `/data/media/0` fallback |

**For Rooted Hardware:** Set Mount Namespace Mode to **Global** (Magisk Manager → Superuser → Shell) for full `/data/media/0` visibility.

---

## 🤝 Join the Builder Crew

Every validated contribution is welcome.

```bash
# 1. Fork the repository
# 2. Create a feature branch
git checkout -b fix/your-improvement

# 3. Commit your changes
git commit -m "fix: describe your improvement"

# 4. Push and open a Pull Request
git push origin fix/your-improvement
```

See [docs/CONTRIBUTING.md](docs/CONTRIBUTING.md) for coding standards and CRLF formatting guidelines.

---

## 💰 Fuel the Project

If Jigar Tools saved your data or hours of hassle, consider fueling future maintenance:

> **UPI ID: `arvindji@fam`**
> *(Compatible with GPay, PhonePe, Paytm, BHIM, and all UPI apps · [Donate Page](https://official-arvind.github.io/jigar-tools/donate.html))*

---

## 📜 FriendlySource License v1.0

Jigar Tools is **free** and will permanently remain so.

- ✅ **Use it** for personal operations without restriction.
- ✅ **Integrate it** into your **free** software (attribution and repo link required).
- ✅ **Contribute** and improve the project.
- 🚫 **Do not monetize or sell this codebase.**

Read the complete license → [LICENSE.md](LICENSE.md)

---

<div align="center">

<img src="https://capsule-render.vercel.app/api?type=waving&color=0:24243e,50:302b63,100:0f0c29&height=140&section=footer&text=Engineered%20with%20raw%20energy%20by%20Arvind%20Ji&fontSize=18&fontColor=ffffff&fontAlignY=65&animation=fadeIn" width="100%"/>

**© 2026 Arvind Ji · [GitHub](https://github.com/official-Arvind) · [Website](https://official-arvind.github.io/jigar-tools/) · [Official Repo](https://github.com/official-Arvind/jigar-tools)**

</div>