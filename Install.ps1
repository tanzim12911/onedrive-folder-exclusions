<#
  Installs OneDrive Folder Exclusions for the current user.

  Right-click this file and choose "Run with PowerShell".

  It copies OneDriveFolderExclusions.ps1 to %LOCALAPPDATA%\Programs\OneDrive Folder Exclusions
  and adds "OneDrive Folder Exclusions" shortcuts to the Start menu and the Desktop.
  Nothing is changed in OneDrive until you save a list in the app.
#>
param(
    [switch]$NoDesktopShortcut,   # only add the Start menu shortcut
    [switch]$NoPause              # don't wait for Enter at the end
)

$ErrorActionPreference = 'Stop'
$appName    = 'OneDrive Folder Exclusions'
$source     = Join-Path $PSScriptRoot 'OneDriveFolderExclusions.ps1'
$installDir = Join-Path $env:LOCALAPPDATA "Programs\$appName"
$target     = Join-Path $installDir 'OneDriveFolderExclusions.ps1'
$failed     = $false

try {
    if (-not (Test-Path -LiteralPath $source)) {
        throw 'OneDriveFolderExclusions.ps1 was not found next to Install.ps1. Extract the whole ZIP first, then run Install.ps1 from there.'
    }

    New-Item -ItemType Directory -Path $installDir -Force | Out-Null
    Copy-Item -LiteralPath $source -Destination $target -Force
    # Files downloaded from the internet are marked as such, and Windows won't run marked scripts.
    Unblock-File -LiteralPath $target

    $powershell = Join-Path $env:WINDIR 'System32\WindowsPowerShell\v1.0\powershell.exe'
    $oneDrive = @("$env:ProgramFiles\Microsoft OneDrive\OneDrive.exe", "$env:LOCALAPPDATA\Microsoft\OneDrive\OneDrive.exe") |
        Where-Object { Test-Path -LiteralPath $_ } | Select-Object -First 1

    $folders = @([Environment]::GetFolderPath('Programs'))
    if (-not $NoDesktopShortcut) { $folders += [Environment]::GetFolderPath('Desktop') }

    $shell = New-Object -ComObject WScript.Shell
    foreach ($folder in $folders) {
        $lnk = $shell.CreateShortcut((Join-Path $folder "$appName.lnk"))
        $lnk.TargetPath       = $powershell
        $lnk.Arguments        = "-NoProfile -ExecutionPolicy RemoteSigned -File `"$target`""
        $lnk.WorkingDirectory = $installDir
        $lnk.WindowStyle      = 7   # minimized; the app hides its console window itself
        $lnk.Description      = 'Choose folder names OneDrive should never upload'
        if ($oneDrive) { $lnk.IconLocation = "$oneDrive,0" }
        $lnk.Save()
        Write-Host "Shortcut created: $($lnk.FullName)"
    }

    Write-Host ''
    Write-Host "Installed to $installDir" -ForegroundColor Green
    Write-Host "Open '$appName' from the Start menu$(if (-not $NoDesktopShortcut) { ' or your Desktop' })."
} catch {
    Write-Host ''
    Write-Host "Install failed: $($_.Exception.Message)" -ForegroundColor Red
    $failed = $true
}

if (-not $NoPause) { Read-Host "`nPress Enter to close" | Out-Null }
if ($failed) { exit 1 }
