# Laptop Deployment Automation Tool

A PowerShell automation system built to solve a real operational problem during a university-wide laptop rollout at the University of the Witwatersrand (Wits). Reduced a slow, manual configuration process across a fleet of 400+ machines to a single click.

> Built in 2025. Used live during the Wits School of Education laptop deployment.

---

## The Problem

Each machine in the rollout required the same lengthy setup sequence — connecting to the network, removing pre-installed security software, installing Office, and deploying a suite of enterprise applications — all done manually, step by step, per machine. At that scale, it was slow, inconsistent, and prone to technician error.

No one asked me to fix it. I just did.

---

## What It Does

Executes a full machine setup in the following sequence:

**1. Network**
- Programmatically creates a WPA2 Wi-Fi profile and connects to the deployment network

**2. Security handover**
- Uninstalls McAfee silently using MCPR.exe
- Disables Windows Defender real-time protection to prevent install conflicts
- Installs AVG Free as the replacement antivirus

**3. Office**
- Mounts an MS Office ISO using `Mount-DiskImage`
- Runs the Office installer silently via a config.xml

**4. Application suite — 11 installs, fully silent**
| Application | Silent flag used |
|---|---|
| Google Chrome | `/silent /install` |
| Microsoft Teams | `-quiet` |
| Adobe Reader | `/sAll /msi /norestart /quiet` |
| Zoom | `/quiet` |
| VLC Media Player | `/S` |
| Citrix Workspace | `/silent /noreboot` |
| SA-SAMS (4-step install) | `/S`, `/quiet` |
| AVG Free | `/quiet /norestart /install` |

SA-SAMS requires 4 sequential installers run in order — this is handled automatically.

**5. Post-install**
- Creates desktop shortcuts for Zoom and Citrix Workspace
- Moves the "Additional Resources" folder to the Desktop
- Copies "Good Computing Practices.txt" to the Desktop
- Verifies MS Office installation by checking Word, Excel, and PowerPoint versions
- Displays a WPF completion popup on success

**Throughout:**
- Real-time progress bar via `Write-Progress` showing current step and percentage
- Every action logged to `install_log.txt` with timestamps via `Tee-Object`

---

## How to Use

> ⚠️ This tool was built for a specific institutional environment. Installer paths, network credentials, and application files are not included. The script is shared for reference and demonstration.

1. Clone the repo
2. Place your installer files under `C:\wsoe\` (or update `$InstallerPath`)
3. Redact or update the Wi-Fi credentials in `Connect-WiFi`
4. Run as Administrator:
```powershell
.\InstallSoftware.ps1
```
Or run the compiled executable directly — no PowerShell required:
```
InstallSoftware.exe
```

---

## Tech Stack

- PowerShell
- PS2EXE (compiled to .exe for technician use)
- WPF / PresentationFramework (completion dialog)
- Windows netsh (Wi-Fi profile management)
- Mount-DiskImage (ISO handling)

---

## Key Engineering Decisions

**Compiled to .exe** — technicians running the deployment don't need PowerShell experience or execution policy changes. One double-click starts the entire process.

**Sequenced teardown before install** — McAfee is fully removed before AVG is installed, and Defender is disabled before any installs run. This prevents AV conflicts that caused failures in the original manual process.

**Citrix handled separately** — Citrix Workspace has an unusually long install time. The script monitors its process with a 10-minute timeout and a live countdown, rather than using a fixed `-Wait`, which would stall or silently time out.

**SA-SAMS multi-step** — SA-SAMS requires 4 installers run in a specific order. The script treats each as a named step so the progress bar and logs remain accurate throughout.

**Tee-Object logging** — logs are written to file and echoed to the console simultaneously, so a technician watching the run and a supervisor reviewing the log afterwards both see the same information.

---

## Security Note

The version of this script in the repository has had the Wi-Fi SSID and password redacted. In the live deployment, credentials were embedded directly — acceptable for an isolated institutional network, but worth noting as a limitation for any future adaptation.

---

## Screenshots

> _Add screenshots of the terminal progress bar and completion popup here_
