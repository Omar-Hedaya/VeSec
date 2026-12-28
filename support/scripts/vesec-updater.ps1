<#
.SYNOPSIS
    Zero-uninstall in-place updater for VeSec on Windows.
.DESCRIPTION
    Downloads the latest Windows release archive from GitHub Releases, waits for
    VeSec.exe / localsend_app.exe to exit, replaces binaries in-place without
    touching settings.json or %APPDATA%\LocalSend user data, and relaunches VeSec.
#>
[CmdletBinding()]
param(
    [string]$InstallDir = $PSScriptRoot,
    [string]$Repo = "Omar-Hedaya/localsend",
    [int]$WaitTimeoutSeconds = 30
)

Set-StrictMode -Version Latest
$ErrorActionPreference = "Stop"

$ApiUrl = "https://api.github.com/repos/$Repo/releases/latest"
$TempRoot = Join-Path $env:TEMP ("vesec-update-" + [guid]::NewGuid().ToString("N"))
$ZipPath = Join-Path $TempRoot "vesec-update.zip"
$ExtractDir = Join-Path $TempRoot "extracted"

try {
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

    New-Item -ItemType Directory -Path $TempRoot -Force | Out-Null
    Write-Host "[VeSec Updater] Downloading $($Asset.name) ..." -ForegroundColor Cyan
    Invoke-WebRequest -Uri $Asset.browser_download_url -OutFile $ZipPath -Headers @{ "User-Agent" = "VeSec-Updater" }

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
    Expand-Archive -Path $ZipPath -DestinationPath $ExtractDir -Force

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

    # Preserve local settings.json if present inside install directory
    $LocalSettings = Join-Path $InstallDir "settings.json"
    $SettingsBackup = $null
    if (Test-Path -Path $LocalSettings) {
        $SettingsBackup = Join-Path $TempRoot "settings.json.bak"
        Copy-Item -Path $LocalSettings -Destination $SettingsBackup -Force
        Write-Host "[VeSec Updater] Preserving existing settings.json" -ForegroundColor Green
    }

    Write-Host "[VeSec Updater] Applying in-place update to $InstallDir ..." -ForegroundColor Cyan
    Copy-Item -Path (Join-Path $SourceDir "*") -Destination $InstallDir -Recurse -Force

    if ($SettingsBackup -and (Test-Path -Path $SettingsBackup)) {
        Copy-Item -Path $SettingsBackup -Destination $LocalSettings -Force
    }

    # Relaunch updated executable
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

    Write-Host "[VeSec Updater] Update complete!" -ForegroundColor Green
}
finally {
    if (Test-Path -Path $TempRoot) {
        Remove-Item -Path $TempRoot -Recurse -Force -ErrorAction SilentlyContinue
    }
}
