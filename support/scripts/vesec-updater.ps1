<#
.SYNOPSIS
    Zero-uninstall in-place updater for VeSec on Windows with visible progress UI, logging, locked-file retries, and automatic rollback.
.DESCRIPTION
    Downloads the latest Windows release archive from GitHub Releases (or uses a
    pre-downloaded -ZipPath), writes a detailed log to %LOCALAPPDATA%\VeSec\update.log,
    waits for VeSec.exe / localsend_app.exe to exit cleanly, verifies SHA-256,
    extracts the archive, backs up existing binaries, copies files with retry for
    locked handles while preserving settings.json / identity.pem / paired-v2.json,
    verifies the new executable exists, rolls back on failure, and relaunches VeSec.
    If an error occurs, the progress window stays open showing the error and log path.
#>
[CmdletBinding()]
param(
    [string]$InstallDir = "",
    [string]$Repo = "Omar-Hedaya/VeSec",
    [string]$ZipPath = "",
    [int]$ParentPid = 0,
    [string]$ExpectedSha256 = "",
    [string]$OldVersion = "",
    [string]$OldVersionCode = "",
    [string]$TargetVersion = "",
    [string]$TargetVersionCode = "",
    [int]$WaitTimeoutSeconds = 45,
    [switch]$Relaunch,
    [switch]$NoWipeUserData,
    [Alias("CheckOnly")]
    [switch]$DryRun
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

# Resolve InstallDir safely under StrictMode (works when run via -File, dot-sourced, or staged copy)
if ([string]::IsNullOrWhiteSpace($InstallDir)) {
    if (-not [string]::IsNullOrWhiteSpace($PSScriptRoot)) {
        $InstallDir = $PSScriptRoot
    }
    elseif ($MyInvocation.MyCommand -and -not [string]::IsNullOrWhiteSpace($MyInvocation.MyCommand.Path)) {
        $InstallDir = Split-Path -Parent $MyInvocation.MyCommand.Path
    }
    else {
        $InstallDir = (Get-Location).Path
    }
}
if ([string]::IsNullOrWhiteSpace($InstallDir)) {
    throw "Could not resolve VeSec install directory. Please pass -InstallDir explicitly."
}
$InstallDir = $InstallDir.TrimEnd('\', '/')

# Default to relaunching and preserving user data even when invoked standalone with no switches.
$ShouldRelaunch = $true
if ($PSBoundParameters.ContainsKey("Relaunch")) {
    $ShouldRelaunch = [bool]$Relaunch
}
$PreserveData = $true
if ($PSBoundParameters.ContainsKey("NoWipeUserData")) {
    $PreserveData = [bool]$NoWipeUserData
}

function Format-QuotedArg {
    param([string]$Value)
    $Escaped = $Value.Replace('"', '\"')
    return '"' + $Escaped + '"'
}

function Test-IsProtectedProgramFilesDir {
    param([string]$PathToCheck)
    if ([string]::IsNullOrWhiteSpace($PathToCheck)) {
        return $false
    }
    try {
        $Normalized = [System.IO.Path]::GetFullPath($PathToCheck).TrimEnd('\', '/')
    }
    catch {
        $Normalized = $PathToCheck.TrimEnd('\', '/')
    }
    $ProtectedRoots = @()
    if (-not [string]::IsNullOrWhiteSpace($env:ProgramFiles)) {
        $ProtectedRoots += $env:ProgramFiles.TrimEnd('\', '/')
    }
    $ProgramFilesX86 = ${env:ProgramFiles(x86)}
    if (-not [string]::IsNullOrWhiteSpace($ProgramFilesX86)) {
        $ProtectedRoots += $ProgramFilesX86.TrimEnd('\', '/')
    }
    foreach ($Root in $ProtectedRoots) {
        if ($Normalized.Equals($Root, [System.StringComparison]::OrdinalIgnoreCase)) {
            return $true
        }
        $Prefix = $Root + '\'
        if ($Normalized.StartsWith($Prefix, [System.StringComparison]::OrdinalIgnoreCase)) {
            return $true
        }
    }
    return $false
}

# Automatic self-elevation (UAC) when updating inside Program Files without Administrator rights.
if (-not $DryRun -and (Test-IsProtectedProgramFilesDir -PathToCheck $InstallDir)) {
    $CurrentIdentity = [Security.Principal.WindowsIdentity]::GetCurrent()
    $CurrentPrincipal = New-Object Security.Principal.WindowsPrincipal($CurrentIdentity)
    $IsAdmin = $CurrentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    if (-not $IsAdmin) {
        $CurrentScriptPath = ""
        if ($MyInvocation.MyCommand -and -not [string]::IsNullOrWhiteSpace($MyInvocation.MyCommand.Path)) {
            $CurrentScriptPath = $MyInvocation.MyCommand.Path
        }
        elseif (-not [string]::IsNullOrWhiteSpace($PSCommandPath)) {
            $CurrentScriptPath = $PSCommandPath
        }
        else {
            $CurrentScriptPath = Join-Path $InstallDir "vesec-updater.ps1"
        }

        $ForwardArgs = @(
            "-NoProfile",
            "-ExecutionPolicy",
            "Bypass",
            "-File",
            (Format-QuotedArg -Value $CurrentScriptPath),
            "-InstallDir",
            (Format-QuotedArg -Value $InstallDir),
            "-Repo",
            (Format-QuotedArg -Value $Repo)
        )
        if (-not [string]::IsNullOrWhiteSpace($ZipPath)) {
            $ForwardArgs += @("-ZipPath", (Format-QuotedArg -Value $ZipPath))
        }
        if ($ParentPid -gt 0) {
            $ForwardArgs += @("-ParentPid", $ParentPid.ToString())
        }
        if (-not [string]::IsNullOrWhiteSpace($ExpectedSha256)) {
            $ForwardArgs += @("-ExpectedSha256", (Format-QuotedArg -Value $ExpectedSha256))
        }
        if (-not [string]::IsNullOrWhiteSpace($OldVersion)) {
            $ForwardArgs += @("-OldVersion", (Format-QuotedArg -Value $OldVersion))
        }
        if (-not [string]::IsNullOrWhiteSpace($OldVersionCode)) {
            $ForwardArgs += @("-OldVersionCode", (Format-QuotedArg -Value $OldVersionCode))
        }
        if (-not [string]::IsNullOrWhiteSpace($TargetVersion)) {
            $ForwardArgs += @("-TargetVersion", (Format-QuotedArg -Value $TargetVersion))
        }
        if (-not [string]::IsNullOrWhiteSpace($TargetVersionCode)) {
            $ForwardArgs += @("-TargetVersionCode", (Format-QuotedArg -Value $TargetVersionCode))
        }
        $ForwardArgs += @("-WaitTimeoutSeconds", $WaitTimeoutSeconds.ToString())
        if ($ShouldRelaunch) {
            $ForwardArgs += "-Relaunch"
        }
        if ($PreserveData) {
            $ForwardArgs += "-NoWipeUserData"
        }

        try {
            Start-Process -FilePath "powershell.exe" -Verb RunAs -ArgumentList $ForwardArgs | Out-Null
            exit 0
        }
        catch {
            $ElevErr = $_.Exception.Message
            Write-Host "ERROR: Administrator permission (UAC) is required to update VeSec in '$InstallDir'. Elevation was canceled or failed: $ElevErr" -ForegroundColor Red
            exit 1
        }
    }
}

$ApiUrl = "https://api.github.com/repos/$Repo/releases/latest"
$BaseTemp = if (-not [string]::IsNullOrWhiteSpace($env:TEMP)) { $env:TEMP } else { [System.IO.Path]::GetTempPath() }
$TempRoot = Join-Path $BaseTemp ("vesec-update-" + [guid]::NewGuid().ToString("N"))
$DownloadedZip = Join-Path $TempRoot "vesec-update.zip"
$ExtractDir = Join-Path $TempRoot "extracted"
$BackupDir = Join-Path $TempRoot "backup"
$ProtectedDataFiles = @("settings.json", "identity.pem", "paired-v2.json")

# Persistent update log at %LOCALAPPDATA%\VeSec\update.log
$LogFile = Join-Path $BaseTemp "vesec-update.log"
if (-not [string]::IsNullOrWhiteSpace($env:LOCALAPPDATA)) {
    $LogDir = Join-Path $env:LOCALAPPDATA "VeSec"
    try {
        if (-not [string]::IsNullOrWhiteSpace($LogDir) -and -not (Test-Path -Path $LogDir)) {
            New-Item -ItemType Directory -Path $LogDir -Force | Out-Null
        }
        $LogFile = Join-Path $LogDir "update.log"
    }
    catch {
        $LogFile = Join-Path $BaseTemp "vesec-update.log"
    }
}

function Write-UpdateLog {
    param([string]$Message, [string]$Level = "INFO")
    if ([string]::IsNullOrWhiteSpace($LogFile)) {
        return
    }
    $Ts = (Get-Date).ToString("yyyy-MM-dd HH:mm:ss.fff")
    $Line = "[$Ts] [$Level] $Message"
    try {
        Add-Content -Path $LogFile -Value $Line -Encoding UTF8
    }
    catch {}
}

function Get-ProtectedFileState {
    param([string]$BaseDir)
    $State = @{}
    if ([string]::IsNullOrWhiteSpace($BaseDir) -or -not (Test-Path -Path $BaseDir)) {
        return $State
    }
    foreach ($Name in $ProtectedDataFiles) {
        if ([string]::IsNullOrWhiteSpace($Name)) {
            continue
        }
        $Full = Join-Path $BaseDir $Name
        if (-not [string]::IsNullOrWhiteSpace($Full) -and (Test-Path -Path $Full)) {
            $State[$Name] = (Get-FileHash -Path $Full -Algorithm SHA256).Hash
        }
    }
    return $State
}

function Copy-DirectoryWithRetry {
    param(
        [string]$Source,
        [string]$Destination,
        [int]$MaxAttempts = 6,
        [int]$DelayMs = 800
    )
    if ([string]::IsNullOrWhiteSpace($Source)) {
        throw "Copy-DirectoryWithRetry called with empty Source path."
    }
    if ([string]::IsNullOrWhiteSpace($Destination)) {
        throw "Copy-DirectoryWithRetry called with empty Destination path."
    }
    if (-not (Test-Path -Path $Destination)) {
        New-Item -ItemType Directory -Path $Destination -Force | Out-Null
    }

    $SourceRoot = (Resolve-Path -Path $Source).Path.TrimEnd('\', '/')
    $Items = Get-ChildItem -Path $SourceRoot -Recurse -Force
    $CopiedCount = 0

    foreach ($Item in $Items) {
        $RelPath = $Item.FullName.Substring($SourceRoot.Length).TrimStart('\', '/')
        if ([string]::IsNullOrWhiteSpace($RelPath)) {
            continue
        }
        $TargetPath = Join-Path $Destination $RelPath
        if ([string]::IsNullOrWhiteSpace($TargetPath)) {
            continue
        }

        if ($Item.PSIsContainer) {
            if (-not (Test-Path -Path $TargetPath)) {
                New-Item -ItemType Directory -Path $TargetPath -Force | Out-Null
            }
            continue
        }

        $TargetDir = Split-Path -Parent $TargetPath
        if (-not [string]::IsNullOrWhiteSpace($TargetDir) -and -not (Test-Path -Path $TargetDir)) {
            New-Item -ItemType Directory -Path $TargetDir -Force | Out-Null
        }

        $Attempt = 0
        $Done = $false
        while (-not $Done) {
            $Attempt++
            try {
                Copy-Item -Path $Item.FullName -Destination $TargetPath -Force -ErrorAction Stop
                $Done = $true
                $CopiedCount++
            }
            catch {
                if ($Attempt -ge $MaxAttempts) {
                    $ErrMsg = $_.Exception.Message
                    Write-UpdateLog -Level "ERROR" -Message "Failed copying '$RelPath' after $MaxAttempts attempts: $ErrMsg"
                    throw "Failed to replace '$RelPath' (file may be locked or permission denied): $ErrMsg"
                }
                $ErrMsg = $_.Exception.Message
                Write-UpdateLog -Level "WARN" -Message "Locked/busy '$RelPath' (attempt $Attempt/$MaxAttempts): $ErrMsg. Retrying..."
                Start-Sleep -Milliseconds $DelayMs
                if ($ProgressForm -and -not $ProgressForm.IsDisposed) {
                    [System.Windows.Forms.Application]::DoEvents()
                }
            }
        }
    }
    return $CopiedCount
}

$ProgressForm = $null
$StatusLabel = $null
$ProgressBar = $null
$LogBox = $null
$CloseButton = $null
$Failed = $false

function Show-UpdaterStatus {
    param([string]$Message, [int]$Percent = -1, [switch]$IsError)
    $Level = if ($IsError) { "ERROR" } else { "INFO" }
    Write-UpdateLog -Level $Level -Message $Message
    $Color = if ($IsError) { "Red" } else { "Cyan" }
    Write-Host "[VeSec Updater] $Message" -ForegroundColor $Color

    if ($ProgressForm -and -not $ProgressForm.IsDisposed) {
        $StatusLabel.Text = $Message
        if ($IsError) {
            $StatusLabel.ForeColor = [System.Drawing.Color]::FromArgb(255, 110, 110)
            $ProgressBar.Style = "Continuous"
            $ProgressBar.Value = 100
        }
        elseif ($Percent -ge 0 -and $Percent -le 100) {
            $StatusLabel.ForeColor = [System.Drawing.Color]::White
            $ProgressBar.Style = "Continuous"
            $ProgressBar.Value = $Percent
        }
        else {
            $StatusLabel.ForeColor = [System.Drawing.Color]::White
            $ProgressBar.Style = "Marquee"
        }

        if ($LogBox -and -not $LogBox.IsDisposed) {
            $Stamp = (Get-Date).ToString("HH:mm:ss")
            $LogBox.AppendText("[$Stamp] $Message`r`n")
            $LogBox.SelectionStart = $LogBox.TextLength
            $LogBox.ScrollToCaret()
        }
        [System.Windows.Forms.Application]::DoEvents()
    }
}

Write-UpdateLog -Message "=== VeSec Updater started ==="
Write-UpdateLog -Message "InstallDir='$InstallDir' ZipPath='$ZipPath' ParentPid=$ParentPid OldVersion='$OldVersion' ($OldVersionCode) TargetVersion='$TargetVersion' ($TargetVersionCode)"

try {
    try {
        Add-Type -AssemblyName System.Windows.Forms -ErrorAction Stop
        Add-Type -AssemblyName System.Drawing -ErrorAction Stop

        $ProgressForm = New-Object System.Windows.Forms.Form
        $ProgressForm.Text = "VeSec Updater"
        $ProgressForm.Size = New-Object System.Drawing.Size(480, 275)
        $ProgressForm.StartPosition = "CenterScreen"
        $ProgressForm.FormBorderStyle = "FixedDialog"
        $ProgressForm.MaximizeBox = $false
        $ProgressForm.MinimizeBox = $false
        $ProgressForm.TopMost = $true
        $ProgressForm.BackColor = [System.Drawing.Color]::FromArgb(12, 15, 20)
        $ProgressForm.ForeColor = [System.Drawing.Color]::White

        $StatusLabel = New-Object System.Windows.Forms.Label
        $StatusLabel.Location = New-Object System.Drawing.Point(18, 16)
        $StatusLabel.Size = New-Object System.Drawing.Size(430, 34)
        $StatusLabel.Font = New-Object System.Drawing.Font("Segoe UI", 10, [System.Drawing.FontStyle]::Bold)
        $StatusLabel.Text = "Preparing VeSec update..."
        $StatusLabel.ForeColor = [System.Drawing.Color]::White
        $ProgressForm.Controls.Add($StatusLabel)

        $ProgressBar = New-Object System.Windows.Forms.ProgressBar
        $ProgressBar.Location = New-Object System.Drawing.Point(18, 54)
        $ProgressBar.Size = New-Object System.Drawing.Size(428, 20)
        $ProgressBar.Style = "Marquee"
        $ProgressForm.Controls.Add($ProgressBar)

        $LogBox = New-Object System.Windows.Forms.TextBox
        $LogBox.Location = New-Object System.Drawing.Point(18, 86)
        $LogBox.Size = New-Object System.Drawing.Size(428, 108)
        $LogBox.Multiline = $true
        $LogBox.ReadOnly = $true
        $LogBox.ScrollBars = "Vertical"
        $LogBox.BackColor = [System.Drawing.Color]::FromArgb(20, 24, 32)
        $LogBox.ForeColor = [System.Drawing.Color]::FromArgb(210, 220, 232)
        $LogBox.Font = New-Object System.Drawing.Font("Consolas", 8.5)
        $ProgressForm.Controls.Add($LogBox)

        $CloseButton = New-Object System.Windows.Forms.Button
        $CloseButton.Location = New-Object System.Drawing.Point(356, 202)
        $CloseButton.Size = New-Object System.Drawing.Size(90, 28)
        $CloseButton.Text = "Close"
        $CloseButton.Enabled = $false
        $CloseButton.BackColor = [System.Drawing.Color]::FromArgb(36, 42, 54)
        $CloseButton.ForeColor = [System.Drawing.Color]::White
        $CloseButton.FlatStyle = "Flat"
        $CloseButton.Add_Click({ $ProgressForm.Close() })
        $ProgressForm.Controls.Add($CloseButton)

        $ProgressForm.Show()
        $ProgressForm.Refresh()
        [System.Windows.Forms.Application]::DoEvents()
    }
    catch {
        Write-UpdateLog -Level "WARN" -Message "WinForms UI unavailable, falling back to console: $($_.Exception.Message)"
        $ProgressForm = $null
    }

    New-Item -ItemType Directory -Path $TempRoot -Force | Out-Null

    if ($ZipPath -and (Test-Path -Path $ZipPath)) {
        Show-UpdaterStatus -Message "Using downloaded archive: $(Split-Path -Leaf $ZipPath)" -Percent 15
        $ActiveZip = $ZipPath
    }
    else {
        Show-UpdaterStatus -Message "Checking latest VeSec release..." -Percent 10
        $Headers = @{
            "User-Agent" = "VeSec-Updater"
            "Accept"     = "application/vnd.github+json"
        }
        $Release = Invoke-RestMethod -Uri $ApiUrl -Headers $Headers -Method Get
        $Tag = $Release.tag_name
        Write-UpdateLog -Message "Latest release resolved: $Tag"

        $Asset = $null
        $Manifest = $null
        $ManifestAsset = $Release.assets | Where-Object { $_.name -eq "version.json" -or $_.name -eq "release-manifest.json" } | Select-Object -First 1
        if ($ManifestAsset -and $ManifestAsset.browser_download_url) {
            try {
                $Manifest = Invoke-RestMethod -Uri $ManifestAsset.browser_download_url -Headers $Headers -Method Get
                $TargetZipName = ""
                if ($Manifest.PSObject.Properties["windows_zip_asset"] -and -not [string]::IsNullOrWhiteSpace($Manifest.windows_zip_asset)) {
                    $TargetZipName = [string]$Manifest.windows_zip_asset
                }
                elseif ($Manifest.PSObject.Properties["assets"] -and $Manifest.assets -and $Manifest.assets.PSObject.Properties["windowsX64"] -and -not [string]::IsNullOrWhiteSpace($Manifest.assets.windowsX64)) {
                    $TargetZipName = [string]$Manifest.assets.windowsX64
                }
                if (-not [string]::IsNullOrWhiteSpace($TargetZipName)) {
                    $Asset = $Release.assets | Where-Object { $_.name -eq $TargetZipName } | Select-Object -First 1
                    if ($Asset) {
                        Write-UpdateLog -Message "Resolved Windows asset from version.json: $($Asset.name)"
                    }
                    else {
                        Write-UpdateLog -Level "WARN" -Message "version.json specified '$TargetZipName' but it was not found in release assets; falling back to pattern matching."
                    }
                }
            }
            catch {
                $ManifestErr = $_.Exception.Message
                Write-UpdateLog -Level "WARN" -Message "Failed to read version.json ($ManifestErr); falling back to pattern matching."
            }
        }

        if (-not $Asset) {
            $ZipAssets = @($Release.assets | Where-Object {
                $_ -and $_.name -and ($_.name -match "(?i)\.zip$") -and ($_.name -notmatch "(?i)source\s*code")
            })
            $Asset = $ZipAssets | Where-Object {
                ($_.name -match "(?i)windows") -and ($_.name -notmatch "(?i)rolling")
            } | Select-Object -First 1
            if (-not $Asset) {
                $Asset = $ZipAssets | Where-Object {
                    $_.name -match "(?i)(windows-x64|win)"
                } | Select-Object -First 1
            }
        }
        if (-not $Asset) {
            $AvailableNames = ($Release.assets | ForEach-Object { $_.name }) -join ", "
            Write-UpdateLog -Level "ERROR" -Message "No compatible Windows .zip asset in $Tag. Available: $AvailableNames"
            throw "No compatible Windows x64 .zip release asset found in $Tag."
        }
        Write-UpdateLog -Message "Selected Windows asset: $($Asset.name)"

        if ($DryRun) {
            $ResolvedVer = $Tag
            if ($Manifest -and $Manifest.PSObject.Properties["version"] -and -not [string]::IsNullOrWhiteSpace($Manifest.version)) {
                $ResolvedVer = [string]$Manifest.version
            }
            $AssetBytes = 0
            if ($Asset.PSObject.Properties["size"] -and $null -ne $Asset.size) {
                $AssetBytes = [long]$Asset.size
            }
            $AssetMb = [math]::Round($AssetBytes / 1MB, 2)
            $AssetUrl = [string]$Asset.browser_download_url
            $Summary = "DRY RUN OK | Version: $ResolvedVer | Tag: $Tag | Asset: $($Asset.name) | Size: $AssetMb MB ($AssetBytes bytes) | URL: $AssetUrl"
            Write-UpdateLog -Message $Summary
            Show-UpdaterStatus -Message $Summary -Percent 100
            Write-Host $Summary -ForegroundColor Cyan
            return
        }

        Show-UpdaterStatus -Message "Downloading $($Asset.name)..." -Percent 20
        Invoke-WebRequest -Uri $Asset.browser_download_url -OutFile $DownloadedZip -Headers @{ "User-Agent" = "VeSec-Updater" }
        $ActiveZip = $DownloadedZip
    }

    # Verify archive SHA-256 digest when supplied by the app
    if ($ExpectedSha256 -and $ExpectedSha256.Trim().Length -eq 64) {
        Show-UpdaterStatus -Message "Verifying update package integrity (SHA-256)..." -Percent 25
        $ActualHash = (Get-FileHash -Path $ActiveZip -Algorithm SHA256).Hash.ToLower()
        $ExpectedHash = $ExpectedSha256.Trim().ToLower()
        if ($ActualHash -ne $ExpectedHash) {
            if ($ActiveZip -and (Test-Path -Path $ActiveZip)) {
                Remove-Item -Path $ActiveZip -Force -ErrorAction SilentlyContinue
            }
            throw "SHA-256 mismatch! Expected $ExpectedHash but got $ActualHash. Corrupt archive removed."
        }
        Show-UpdaterStatus -Message "SHA-256 verified OK." -Percent 30
    }

    # Stage 1: Wait for the old VeSec process to exit cleanly
    $ProcessNames = @("VeSec", "localsend_app")
    $Deadline = (Get-Date).AddSeconds($WaitTimeoutSeconds)
    $NotifiedWait = $false
    while ($true) {
        $ParentRunning = $null
        if ($ParentPid -gt 0) {
            $ParentRunning = Get-Process -Id $ParentPid -ErrorAction SilentlyContinue
        }
        $Running = Get-Process -Name $ProcessNames -ErrorAction SilentlyContinue
        if (-not $ParentRunning -and -not $Running) {
            break
        }
        if ((Get-Date) -gt $Deadline) {
            throw "Timed out waiting for VeSec.exe to exit after ${WaitTimeoutSeconds}s. Please close VeSec and retry."
        }
        if (-not $NotifiedWait) {
            Show-UpdaterStatus -Message "Waiting for old VeSec.exe process to exit..." -Percent 35
            $NotifiedWait = $true
        }
        else {
            if ($ProgressForm -and -not $ProgressForm.IsDisposed) {
                [System.Windows.Forms.Application]::DoEvents()
            }
        }
        Start-Sleep -Milliseconds 600
    }
    Show-UpdaterStatus -Message "Old process exited cleanly." -Percent 40

    # Stage 2: Extract downloaded ZIP package
    Show-UpdaterStatus -Message "Extracting update package..." -Percent 50
    Expand-Archive -Path $ActiveZip -DestinationPath $ExtractDir -Force

    $SourceDir = $ExtractDir
    $TopItems = Get-ChildItem -Path $ExtractDir
    if ($TopItems.Count -eq 1 -and $TopItems[0].PSIsContainer) {
        $SourceDir = $TopItems[0].FullName
    }
    $ExtractedExe = Join-Path $SourceDir "VeSec.exe"
    if (-not (Test-Path -Path $ExtractedExe)) {
        $ExtractedExe = Join-Path $SourceDir "localsend_app.exe"
    }
    if (-not (Test-Path -Path $ExtractedExe)) {
        throw "Extracted archive does not contain VeSec.exe or localsend_app.exe."
    }

    if ([string]::IsNullOrWhiteSpace($InstallDir)) {
        throw "VeSec install directory is empty or unresolved."
    }
    if (-not (Test-Path -Path $InstallDir)) {
        New-Item -ItemType Directory -Path $InstallDir -Force | Out-Null
    }

    # Snapshot user data files before update (local install dir + %APPDATA%)
    $LocalDataBefore = @{}
    $AppDataBefore = @{}
    if ($PreserveData) {
        $LocalDataBefore = Get-ProtectedFileState -BaseDir $InstallDir
        $AppDataDirs = @()
        if (-not [string]::IsNullOrWhiteSpace($env:APPDATA)) {
            $AppDataDirs = @(
                (Join-Path $env:APPDATA "LocalSend"),
                (Join-Path $env:APPDATA "VeSec")
            ) | Where-Object { -not [string]::IsNullOrWhiteSpace($_) -and (Test-Path -Path $_) }
        }
        foreach ($Dir in $AppDataDirs) {
            $AppDataBefore[$Dir] = Get-ProtectedFileState -BaseDir $Dir
        }
    }

    # Back up existing installation binaries for rollback on failure
    $HasBackup = $false
    if (-not [string]::IsNullOrWhiteSpace($InstallDir) -and -not [string]::IsNullOrWhiteSpace($BackupDir)) {
        $ExistingItems = Get-ChildItem -Path $InstallDir -Force -ErrorAction SilentlyContinue
        if ($ExistingItems -and $ExistingItems.Count -gt 0) {
            Show-UpdaterStatus -Message "Backing up current installation..." -Percent 62
            if (-not (Test-Path -Path $BackupDir)) {
                New-Item -ItemType Directory -Path $BackupDir -Force | Out-Null
            }
            Copy-Item -Path (Join-Path $InstallDir "*") -Destination $BackupDir -Recurse -Force
            $HasBackup = $true
        }
    }

    # Stage 3: Copy/replace files with locked-file retry
    try {
        Show-UpdaterStatus -Message "Replacing files in $InstallDir..." -Percent 75
        $Copied = Copy-DirectoryWithRetry -Source $SourceDir -Destination $InstallDir
        Show-UpdaterStatus -Message "Replaced $Copied files successfully." -Percent 85

        if ($PreserveData) {
            foreach ($Name in $LocalDataBefore.Keys) {
                $BackupFile = Join-Path $BackupDir $Name
                $TargetFile = Join-Path $InstallDir $Name
                if (-not [string]::IsNullOrWhiteSpace($BackupFile) -and (Test-Path -Path $BackupFile) -and -not [string]::IsNullOrWhiteSpace($TargetFile)) {
                    Copy-Item -Path $BackupFile -Destination $TargetFile -Force
                    Write-UpdateLog -Message "Preserved existing local $Name"
                }
            }
        }
    }
    catch {
        $CopyErr = $_.Exception.Message
        Write-UpdateLog -Level "ERROR" -Message "Copy failed: $CopyErr"
        if ($HasBackup -and -not [string]::IsNullOrWhiteSpace($BackupDir) -and (Test-Path -Path $BackupDir) -and -not [string]::IsNullOrWhiteSpace($InstallDir)) {
            Show-UpdaterStatus -Message "Update failed - rolling back previous files..." -Percent 80 -IsError
            try {
                Copy-DirectoryWithRetry -Source $BackupDir -Destination $InstallDir -MaxAttempts 4 -DelayMs 500 | Out-Null
                Write-UpdateLog -Message "Rollback completed."
            }
            catch {
                $RollbackErr = $_.Exception.Message
                Write-UpdateLog -Level "ERROR" -Message "Rollback error: $RollbackErr"
            }
        }
        throw
    }

    # Verify copied executable exists and is non-empty
    $ExePath = Join-Path $InstallDir "VeSec.exe"
    if (-not (Test-Path -Path $ExePath)) {
        $ExePath = Join-Path $InstallDir "localsend_app.exe"
    }
    if ([string]::IsNullOrWhiteSpace($ExePath) -or -not (Test-Path -Path $ExePath)) {
        throw "Verification failed: updated executable is missing at '$ExePath'."
    }
    $ExeSize = (Get-Item -Path $ExePath).Length
    if ($ExeSize -le 0) {
        throw "Verification failed: updated executable is empty at '$ExePath'."
    }
    Write-UpdateLog -Message "Verified updated binary at '$ExePath' ($ExeSize bytes)."

    # Verify protected user data files remain intact
    if ($PreserveData) {
        $LocalDataAfter = Get-ProtectedFileState -BaseDir $InstallDir
        foreach ($Name in $LocalDataBefore.Keys) {
            if (-not $LocalDataAfter.ContainsKey($Name) -or $LocalDataAfter[$Name] -ne $LocalDataBefore[$Name]) {
                throw "Integrity check failed: local user data file '$Name' changed during update."
            }
        }
        foreach ($Dir in $AppDataBefore.Keys) {
            $DirAfter = Get-ProtectedFileState -BaseDir $Dir
            foreach ($Name in $AppDataBefore[$Dir].Keys) {
                if (-not $DirAfter.ContainsKey($Name) -or $DirAfter[$Name] -ne $AppDataBefore[$Dir][$Name]) {
                    throw "Integrity check failed: '$Name' in '$Dir' changed during update."
                }
            }
        }
        Write-UpdateLog -Message "User data integrity verified."
    }

    # Stage 4: Relaunch updated executable
    if ($ShouldRelaunch) {
        Show-UpdaterStatus -Message "Relaunching updated VeSec..." -Percent 95
        Start-Process -FilePath $ExePath -WorkingDirectory $InstallDir
        Write-UpdateLog -Message "Relaunched '$ExePath'."
    }

    Show-UpdaterStatus -Message "Update complete!" -Percent 100
    Start-Sleep -Milliseconds 900
}
catch {
    $Failed = $true
    $ErrText = $_.Exception.Message
    $ErrDetail = $_.Exception.ToString()
    Show-UpdaterStatus -Message "UPDATE FAILED: $ErrText`r`nLog: $LogFile" -IsError
    Write-UpdateLog -Level "ERROR" -Message "Fatal updater error: $ErrDetail"

    if ($ProgressForm -and -not $ProgressForm.IsDisposed) {
        $ProgressForm.Text = "VeSec Updater - Error"
        if ($CloseButton) {
            $CloseButton.Enabled = $true
            $CloseButton.Focus()
        }
        # Keep window visible until the user explicitly closes it so errors are never hidden.
        [System.Windows.Forms.Application]::Run($ProgressForm) | Out-Null
    }
    else {
        Write-Host ""
        Write-Host "See log for details: $LogFile" -ForegroundColor Yellow
        try { Read-Host "Press Enter to exit" | Out-Null } catch {}
    }
}
finally {
    if ($ProgressForm -and -not $ProgressForm.IsDisposed) {
        $ProgressForm.Close()
        $ProgressForm.Dispose()
    }
    if (-not [string]::IsNullOrWhiteSpace($TempRoot) -and (Test-Path -Path $TempRoot)) {
        Remove-Item -Path $TempRoot -Recurse -Force -ErrorAction SilentlyContinue
    }
    Write-UpdateLog -Message "=== VeSec Updater finished (failed=$Failed) ==="
}

if ($Failed) {
    exit 1
}
