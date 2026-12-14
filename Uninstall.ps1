<#
  Removes OneDrive Folder Exclusions (the app and its shortcuts) for the current user.

  Right-click this file and choose "Run with PowerShell".

  If you still have folders excluded, it asks whether to remove those exclusions too.
  Answer No to keep OneDrive skipping them after the app is gone.
#>
param(
    [switch]$RemoveExclusions,   # also clear the excluded-folder list without asking
    [switch]$NoPause             # don't ask anything; keep exclusions unless -RemoveExclusions
)

$appName    = 'OneDrive Folder Exclusions'
$installDir = Join-Path $env:LOCALAPPDATA "Programs\$appName"
$policyKey  = 'HKLM:\SOFTWARE\Policies\Microsoft\OneDrive\EnableODIgnoreFolderListFromGPO'
$policyPath = 'HKLM\SOFTWARE\Policies\Microsoft\OneDrive\EnableODIgnoreFolderListFromGPO'

foreach ($folder in [Environment]::GetFolderPath('Programs'), [Environment]::GetFolderPath('Desktop')) {
    $lnk = Join-Path $folder "$appName.lnk"
    if (Test-Path -LiteralPath $lnk) { Remove-Item -LiteralPath $lnk -Force; Write-Host "Removed $lnk" }
}
if (Test-Path -LiteralPath $installDir) { Remove-Item -LiteralPath $installDir -Recurse -Force; Write-Host "Removed $installDir" }

if (Test-Path $policyKey) {
    $k = Get-Item $policyKey
    $names = @($k.GetValueNames() | ForEach-Object { $k.GetValue($_) } | Where-Object { $_ })
    if ($names.Count -gt 0) {
        Write-Host ''
        Write-Host "OneDrive is still skipping folders named: $($names -join ', ')" -ForegroundColor Yellow
        $remove = $RemoveExclusions
        if (-not $remove -and -not $NoPause) {
            $remove = (Read-Host 'Remove these exclusions too? OneDrive will then upload those folders. (y/N)') -match '^(y|yes)$'
        }
        if ($remove) {
            try {
                $p = Start-Process reg.exe -Verb RunAs -Wait -PassThru -WindowStyle Hidden -ArgumentList 'delete', "`"$policyPath`"", '/f'
                if ($p.ExitCode -eq 0) { Write-Host 'Exclusions removed. Restart OneDrive (or your PC) to apply.' -ForegroundColor Green }
                else { Write-Host 'Could not remove the exclusions.' -ForegroundColor Red }
            } catch {
                Write-Host 'Admin permission was declined; the exclusions were kept.' -ForegroundColor Yellow
            }
        } else {
            Write-Host 'Exclusions kept.'
        }
    }
}

Write-Host ''
Write-Host "$appName has been uninstalled." -ForegroundColor Green
if (-not $NoPause) { Read-Host "`nPress Enter to close" | Out-Null }
