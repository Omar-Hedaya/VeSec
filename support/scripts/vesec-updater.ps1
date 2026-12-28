<#
.SYNOPSIS
    Zero-uninstall in-place updater for VeSec on Windows with automatic rollback.
.DESCRIPTION
    Downloads the latest Windows release archive from GitHub Releases (or uses a
    pre-downloaded -ZipPath), waits for VeSec.exe / localsend_app.exe to exit,
    backs up existing binaries, replaces binaries in-place while preserving
    settings.json, identity.pem, paired-v2.json, and %APPDATA%\LocalSend user data,
    rolls back automatically on failure, and relaunches VeSec.
#>
[CmdletBinding()]
param(
    [string]$InstallDir = $PSScriptRoot,
    [string]$Repo = "Omar-Hedaya/localsend",
    [string]$ZipPath = "",
    [int]$WaitTimeoutSeconds = 30,
    [switch]$Relaunch,
    [switch]$NoWipeUserData
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

# Default to relaunching and preserving user data even when invoked standalone with no switches.
$ShouldRelaunch = $true
if ($PSBoundParameters.ContainsKey("Relaunch")) {
    $ShouldRelaunch = [bool]$Relaunch
}
$PreserveData = $true
if ($PSBoundParameters.ContainsKey("NoWipeUserData")) {
    $PreserveData = [bool]$NoWipeUserData
}

$ApiUrl = "https://api.github.com/repos/$Repo/releases/latest"
$TempRoot = Join-Path $env:TEMP ("vesec-update-" + [guid]::NewGuid().ToString("N"))
$DownloadedZip = Join-Path $TempRoot "vesec-update.zip"
$ExtractDir = Join-Path $TempRoot "extracted"
$BackupDir = Join-Path $TempRoot "backup"
$ProtectedDataFiles = @("settings.json", "identity.pem", "paired-v2.json")

function Get-ProtectedFileState {
    param([string]$BaseDir)
    $State = @{}
    if (-not (Test-Path -Path $BaseDir)) {
        return $State
    }
    foreach ($Name in $ProtectedDataFiles) {
        $Full = Join-Path $BaseDir $Name
        if (Test-Path -Path $Full) {
            $State[$Name] = (Get-FileHash -Path $Full -Algorithm SHA256).Hash
        }
    }
    return $State
}

try {
    New-Item -ItemType Directory -Path $TempRoot -Force | Out-Null

    if ($ZipPath -and (Test-Path -Path $ZipPath)) {
        Write-Host "[VeSec Updater] Using local release archive: $ZipPath" -ForegroundColor Cyan
        $ActiveZip = $ZipPath
    } else {
        Write-Host "[VeSec Updater] Checking latest release at $ApiUrl ..." -ForegroundColor Cyan
        $Headers = @{
            "User-Agent" = "VeSec-Updater"
            "Accept"     = "application/vnd.github+json"
        }
        $Release = Invoke-RestMethod -Uri $ApiUrl -Headers $Headers -Method Get
        $Tag = $Release.tag_name
        Write-Host "[VeSec Updater] Latest release: $Tag" -ForegroundColor Cyan

        # Prefer vesec-*-windows-x64.zip, fallback to localsend-mod-windows-x64.zip, then any windows x64 zip
        $Asset = $Release.assets | Where-Object { $_.name -like "vesec-*-windows-x64.zip" -or $_.name -eq "vesec-windows-x64.zip" } | Select-Object -First 1
        if (-not $Asset) {
            $Asset = $Release.assets | Where-Object { $_.name -eq "localsend-mod-windows-x64.zip" } | Select-Object -First 1
        }
        if (-not $Asset) {
            $Asset = $Release.assets | Where-Object { $_.name -match "windows.*(x64|x86_64).*\.zip$" } | Select-Object -First 1
        }
        if (-not $Asset) {
            throw "No compatible Windows x64 .zip release asset found in $Tag."
        }

        Write-Host "[VeSec Updater] Downloading $($Asset.name) ..." -ForegroundColor Cyan
        Invoke-WebRequest -Uri $Asset.browser_download_url -OutFile $DownloadedZip -Headers @{ "User-Agent" = "VeSec-Updater" }
        $ActiveZip = $DownloadedZip
    }

    # Wait for running app instances to exit before overwriting binaries
    $ProcessNames = @("VeSec", "localsend_app")
    $Deadline = (Get-Date).AddSeconds($WaitTimeoutSeconds)
    while ($true) {
        $Running = Get-Process -Name $ProcessNames -ErrorAction SilentlyContinue
        if (-not $Running) {
            break
        }
        if ((Get-Date) -gt $Deadline) {
            throw "Timed out waiting for VeSec / localsend_app to close. Please close the app and re-run this script."
        }
        Write-Host "[VeSec Updater] Waiting for app to exit ($($Running.Name -join ', '))..." -ForegroundColor Yellow
        Start-Sleep -Seconds 1
    }

    Write-Host "[VeSec Updater] Extracting archive..." -ForegroundColor Cyan
    Expand-Archive -Path $ActiveZip -DestinationPath $ExtractDir -Force

    # Handle archives that wrap files inside a single top-level folder
    $SourceDir = $ExtractDir
    $TopItems = Get-ChildItem -Path $ExtractDir
    if ($TopItems.Count -eq 1 -and $TopItems[0].PSIsContainer) {
        $SourceDir = $TopItems[0].FullName
    }

    # Ensure install directory exists (never wipe %APPDATA%\LocalSend or user data)
    if (-not (Test-Path -Path $InstallDir)) {
        New-Item -ItemType Directory -Path $InstallDir -Force | Out-Null
    }

    # Snapshot user data files before update (local install dir + %APPDATA%)
    $LocalDataBefore = @{}
    $AppDataBefore = @{}
    if ($PreserveData) {
        $LocalDataBefore = Get-ProtectedFileState -BaseDir $InstallDir
        $AppDataDirs = @(
            (Join-Path $env:APPDATA "LocalSend"),
            (Join-Path $env:APPDATA "VeSec")
        ) | Where-Object { $_ -and (Test-Path -Path $_) }
        foreach ($Dir in $AppDataDirs) {
            $AppDataBefore[$Dir] = Get-ProtectedFileState -BaseDir $Dir
        }
    }

    # Back up existing installation binaries & local settings for rollback on failure
    $HasBackup = $false
    $ExistingItems = Get-ChildItem -Path $InstallDir -Force -ErrorAction SilentlyContinue
    if ($ExistingItems -and $ExistingItems.Count -gt 0) {
        Write-Host "[VeSec Updater] Backing up existing files for rollback safety..." -ForegroundColor Cyan
        New-Item -ItemType Directory -Path $BackupDir -Force | Out-Null
        Copy-Item -Path (Join-Path $InstallDir "*") -Destination $BackupDir -Recurse -Force
        $HasBackup = $true
    }

    try {
        Write-Host "[VeSec Updater] Applying in-place update to $InstallDir ..." -ForegroundColor Cyan
        Copy-Item -Path (Join-Path $SourceDir "*") -Destination $InstallDir -Recurse -Force

        # Restore any protected local user data files that existed before extraction
        if ($PreserveData) {
            foreach ($Name in $LocalDataBefore.Keys) {
                $BackupFile = Join-Path $BackupDir $Name
                $TargetFile = Join-Path $InstallDir $Name
                if (Test-Path -Path $BackupFile) {
                    Copy-Item -Path $BackupFile -Destination $TargetFile -Force
                    Write-Host "[VeSec Updater] Preserved existing $Name" -ForegroundColor Green
                }
            }
        }
    }
    catch {
        Write-Warning "[VeSec Updater] Update failed: $($_.Exception.Message)"
        if ($HasBackup -and (Test-Path -Path $BackupDir)) {
            Write-Host "[VeSec Updater] Rolling back previous binaries..." -ForegroundColor Yellow
            Copy-Item -Path (Join-Path $BackupDir "*") -Destination $InstallDir -Recurse -Force
            Write-Host "[VeSec Updater] Rollback complete." -ForegroundColor Yellow
        }
        throw
    }

    # Verify protected user data files remain intact (local + %APPDATA%)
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
        Write-Host "[VeSec Updater] Verified user data integrity (settings.json, identity.pem, paired-v2.json)." -ForegroundColor Green
    }

    # Relaunch updated executable
    if ($ShouldRelaunch) {
        $ExePath = Join-Path $InstallDir "VeSec.exe"
        if (-not (Test-Path -Path $ExePath)) {
            $ExePath = Join-Path $InstallDir "localsend_app.exe"
        }
        if (Test-Path -Path $ExePath) {
            Write-Host "[VeSec Updater] Launching $ExePath ..." -ForegroundColor Green
            Start-Process -FilePath $ExePath -WorkingDirectory $InstallDir
        } else {
            Write-Warning "[VeSec Updater] Update extracted, but could not find VeSec.exe or localsend_app.exe to relaunch."
        }
    }

    Write-Host "[VeSec Updater] Update complete!" -ForegroundColor Green
}
finally {
    if (Test-Path -Path $TempRoot) {
        Remove-Item -Path $TempRoot -Recurse -Force -ErrorAction SilentlyContinue
    }
}
