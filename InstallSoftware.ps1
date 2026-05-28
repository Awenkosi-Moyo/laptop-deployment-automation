param ( [string]$InstallerPath = "C:\wsoe" )

$LogFile = Join-Path $InstallerPath "install_log.txt"
$ErrorActionPreference = "Stop"

# Logging function
function Log {
    param ( [string]$Message )
    $timestamp = Get-Date -Format "yyyy-MM-dd HH:mm:ss"
    "$timestamp - $Message" | Tee-Object -FilePath $LogFile -Append
}

# Function to connect to Wi-Fi
function Connect-WiFi {
    param (
        [string]$SSID = "YOUR_SSID",
        [string]$Password = "YOUR PASSWORD"
    )

    Log "Attempting to connect to Wi-Fi network '$SSID'..."

    $profileXml = @"
<?xml version="1.0"?>
<WLANProfile xmlns="http://www.microsoft.com/networking/WLAN/profile/v1">
    <name>$SSID</name>
    <SSIDConfig>
        <SSID>
            <name>$SSID</name>
        </SSID>
    </SSIDConfig>
    <connectionType>ESS</connectionType>
    <connectionMode>manual</connectionMode>
    <MSM>
        <security>
            <authEncryption>
                <authentication>WPA2PSK</authentication>
                <encryption>AES</encryption>
                <useOneX>false</useOneX>
            </authEncryption>
            <sharedKey>
                <keyType>passPhrase</keyType>
                <protected>false</protected>
                <keyMaterial>$Password</keyMaterial>
            </sharedKey>
        </security>
    </MSM>
</WLANProfile>
"@

    $tempProfilePath = "$env:TEMP\$SSID.xml"
    $profileXml | Out-File -Encoding UTF8 -FilePath $tempProfilePath

    netsh wlan add profile filename="$tempProfilePath" user=all | Out-Null
    netsh wlan connect name="$SSID" | Out-Null

    for ($i = 1; $i -le 15; $i++) {
        Start-Sleep -Seconds 1
        $status = netsh wlan show interfaces | Select-String "SSID" | Select-String -NotMatch "BSSID"
        if ($status -and $status.ToString().Contains($SSID)) {
            Log "Connected to Wi-Fi '$SSID'."
            return
        }
    }

    Log "Failed to connect to Wi-Fi '$SSID'."
}

# Create desktop shortcut
function Create-DesktopShortcut {
    param ( [string]$ShortcutName, [string]$TargetPath )
    $WScriptShell = New-Object -ComObject WScript.Shell
    $DesktopPath = [Environment]::GetFolderPath("Desktop")
    $Shortcut = $WScriptShell.CreateShortcut("$DesktopPath\$ShortcutName.lnk")
    $Shortcut.TargetPath = $TargetPath
    $Shortcut.Save()
    Log "Shortcut created on desktop for '$ShortcutName'."
}

# Disable Windows Defender
function Disable-WindowsDefender {
    Log "Disabling Windows Defender..."
    try {
        Set-MpPreference -DisableRealtimeMonitoring $true
        Log "Windows Defender real-time protection is disabled."
    } catch {
        Log "Error disabling Windows Defender: $($_.Exception.Message)"
    }
}

# Uninstall McAfee
function Uninstall-McAfee {
    Log "Attempting to uninstall McAfee..."
    $MCPRToolPath = Join-Path $InstallerPath "MCPR.exe"
    if (Test-Path $MCPRToolPath) {
        try {
            Start-Process -FilePath $MCPRToolPath -ArgumentList "/silent" -Wait -NoNewWindow
            Log "McAfee uninstalled successfully."
        } catch {
            Log "Error uninstalling McAfee: $($_.Exception.Message)"
        }
    } else {
        Log "MCPR tool not found at path: $MCPRToolPath"
    }
}

# Mount ISO for Office
function Mount-ISO {
    param ( [string]$ISOPath )
    try {
        Mount-DiskImage -ImagePath $ISOPath
        $diskImage = Get-DiskImage -ImagePath $ISOPath
        $driveLetter = (Get-Volume -DiskImage $diskImage).DriveLetter
        if ($driveLetter) {
            $setupPath = "${driveLetter}:\OInstal.exe"
            if (Test-Path $setupPath) {
                Log "Running Office setup from: $setupPath"
                Start-Process $setupPath -ArgumentList "/configure config.xml" -Wait -NoNewWindow
                Log "MS Office installed successfully."
            } else {
                Log "OInstal.exe not found."
            }
        }
    } catch {
        Log "Error mounting ISO: $($_.Exception.Message)"
    }
}

# Install app silently
function Install-App {
    param ( [string]$AppName, [string]$InstallerFile, [string]$Arguments, [int]$Step, [int]$TotalSteps )
    $InstallerFullPath = Join-Path $InstallerPath $InstallerFile

    Write-Progress -Activity "Installing Applications" -Status "Installing $AppName ($Step/$TotalSteps)..." -PercentComplete (($Step / $TotalSteps) * 100)

    if (Test-Path $InstallerFullPath) {
        try {
            Log "Installing '$AppName'..."

            if ($AppName -eq "Citrix Workspace") {
                # Start Citrix install and monitor
                $citrixProcess = Start-Process -FilePath $InstallerFullPath -ArgumentList $Arguments -PassThru
                $maxSeconds = 600 # 10 minutes
                for ($t = 1; $t -le $maxSeconds; $t++) {
                    if ($citrixProcess.HasExited) { break } # Stop early if done
                    $remaining = $maxSeconds - $t
                    Write-Progress -Activity "Installing Citrix Workspace" -Status "Estimated time remaining: $remaining seconds" -PercentComplete (($t / $maxSeconds) * 100)
                    Start-Sleep -Seconds 1
                }
                if (-not $citrixProcess.HasExited) {
                    $citrixProcess.WaitForExit()
                }
            } else {
                $process = Start-Process -FilePath $InstallerFullPath -ArgumentList $Arguments -Wait -NoNewWindow -PassThru
            }

            # Citrix shortcut creation
            if ($AppName -eq "Citrix Workspace") {
                $startMenuShortcut = "C:\ProgramData\Microsoft\Windows\Start Menu\Programs\Citrix Workspace.lnk"
                $desktopPath = [Environment]::GetFolderPath("Desktop")
                $desktopShortcut = Join-Path $desktopPath "Citrix Workspace.lnk"

                if (Test-Path $startMenuShortcut) {
                    Copy-Item $startMenuShortcut $desktopShortcut -Force
                    Log "Citrix Workspace shortcut copied to desktop."
                } else {
                    Log "Citrix Workspace Start Menu shortcut not found."
                }
            }

            # Zoom shortcut creation
            if ($AppName -eq "Zoom") {
                $ZoomPath = "C:\Users\ICT2025\AppData\Roaming\Microsoft\Windows\Start Menu\Programs\Zoom\Zoom Workplace.lnk"
                if (Test-Path $ZoomPath) {
                    Create-DesktopShortcut "Zoom" $ZoomPath
                }
            }

            Log "'$AppName' installed successfully."
        } catch {
            Log "Error installing '$AppName': $($_.Exception.Message)"
        }
    } else {
        Log "Installer for '$AppName' not found at $InstallerFullPath"
    }
}

# Move "Additional Resources"
function Move-AdditionalResources {
    $sourceFolder = Join-Path $InstallerPath "Additional Resources"
    $desktopPath = [Environment]::GetFolderPath("Desktop")
    $destinationFolder = Join-Path $desktopPath "Additional Resources"
    if (Test-Path $sourceFolder) {
        try {
            Move-Item $sourceFolder $destinationFolder
            Log "'Additional Resources' folder moved to Desktop."
        } catch {
            Log "Error moving 'Additional Resources': $($_.Exception.Message)"
        }
    } else {
        Log "'Additional Resources' not found."
    }
}

# Copy "Good Computing Practices.txt"
function Copy-GoodComputingPractices {
    $sourceFile = Join-Path $InstallerPath "Good Computing Practices.txt"
    $desktopPath = [Environment]::GetFolderPath("Desktop")
    $destinationFile = Join-Path $desktopPath "Good Computing Practices.txt"
    if (Test-Path $sourceFile) {
        try {
            Copy-Item $sourceFile $destinationFile
            Log "'Good Computing Practices.txt' copied to Desktop."
        } catch {
            Log "Error copying 'Good Computing Practices.txt': $($_.Exception.Message)"
        }
    } else {
        Log "'Good Computing Practices.txt' not found."
    }
}

# Application list — Citrix last, AVG before Citrix
$Applications = @(
    @{ Name = "Citrix Workspace"; File = "CitrixWorkspaceFullInstaller.exe"; Args = "/silent /noreboot" }
    @{ Name = "Google Chrome"; File = "ChromeStandaloneSetup64.exe"; Args = "/silent /install" },
    @{ Name = "Microsoft Teams"; File = "Teams_windows_x64.exe"; Args = "-quiet" },
    @{ Name = "Adobe Reader"; File = "AcroRdrDC2100120155_en_US.exe"; Args = "/sAll /msi /norestart /quiet" },
    @{ Name = "Zoom"; File = "ZoomInstaller.exe"; Args = "/quiet" },
    @{ Name = "VLC Player"; File = "vlc-3.0.21-win32.exe"; Args = "/S" },
    @{ Name = "SA-SAMS Step 1"; File = "SASAMS Installation file\setup.exe"; Args = "/S" },
    @{ Name = "SA-SAMS Step 2"; File = "SASAMS Installation file\EdusolSAMSProgramFiles.exe"; Args = "/quiet" },
    @{ Name = "SA-SAMS Step 3"; File = "SASAMS Installation file\SA-SAMS 19.3.0.exe"; Args = "/quiet" },
    @{ Name = "SA-SAMS Step 4"; File = "SASAMS Installation file\SA-SAMS - Patch 25.1.0.exe"; Args = "/quiet" },
    @{ Name = "AVG Free"; File = "avg_antivirus_free_offline_setup.exe"; Args = "/quiet /norestart /install" }
)

# Execution
Connect-WiFi -SSID "WsOE" -Password "wsoe2022"
Disable-WindowsDefender
Uninstall-McAfee

$isoPath = "C:\wsoe\MS 2013 to 2019\Office_2016_2019_x64_16.0.13426.20294 [FileCR].ISO"
Mount-ISO -ISOPath $isoPath

Move-AdditionalResources
Copy-GoodComputingPractices

$totalSteps = $Applications.Count
$step = 0

foreach ($app in $Applications) {
    $step++
    Install-App -AppName $app.Name -InstallerFile $app.File -Arguments $app.Args -Step $step -TotalSteps $totalSteps
}

Write-Progress -Activity "Installation Complete" -Status "All applications installed." -PercentComplete 100

# Show completion popup
Add-Type -AssemblyName PresentationFramework
[System.Windows.MessageBox]::Show("All installations have completed successfully.", "Installation Complete", 'OK', 'Information')

Log "All installations completed successfully."

# Check Office Activation (LAST STEP)
Log "Checking Microsoft Office activation..."
$officeApps = @("winword", "excel", "powerpnt")
foreach ($app in $officeApps) {
    $path = (Get-Command $app.exe -ErrorAction SilentlyContinue).Source
    if ($path) {
        $version = (Get-ItemProperty $path).VersionInfo.ProductVersion
        Log "$app is installed. Version: $version"
    } else {
        Log "$app is not installed."
    }
}
