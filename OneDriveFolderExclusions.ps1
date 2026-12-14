# OneDrive Folder Exclusions
#
# A small window for managing OneDrive's "Exclude specific kinds of folders from being uploaded"
# policy (HKLM\SOFTWARE\Policies\Microsoft\OneDrive\EnableODIgnoreFolderListFromGPO).
# Any folder whose name is on the list is never uploaded, wherever it is in OneDrive.
#
# Saving writes a plain .reg file and imports it with Windows' own reg.exe (one admin prompt,
# shown as "Registry Console Tool"), then restarts OneDrive so it reads the new list.
# To undo everything, remove all names and save.
#
# Install with Install.ps1, or run directly:
#   powershell -NoProfile -ExecutionPolicy RemoteSigned -File OneDriveFolderExclusions.ps1

Add-Type -AssemblyName System.Windows.Forms, System.Drawing
Add-Type -Namespace Win32 -Name Native -MemberDefinition @'
[DllImport("user32.dll")] public static extern bool SetProcessDPIAware();
[DllImport("kernel32.dll")] public static extern IntPtr GetConsoleWindow();
[DllImport("user32.dll")] public static extern bool ShowWindow(IntPtr hWnd, int nCmdShow);
'@
[void][Win32.Native]::ShowWindow([Win32.Native]::GetConsoleWindow(), 0)   # hide the PowerShell console behind the window
[void][Win32.Native]::SetProcessDPIAware()
[System.Windows.Forms.Application]::EnableVisualStyles()

$PolicyKey = 'HKLM:\SOFTWARE\Policies\Microsoft\OneDrive\EnableODIgnoreFolderListFromGPO'
$PolicyRegPath = 'HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\OneDrive\EnableODIgnoreFolderListFromGPO'

# A .reg file that replaces the whole list: delete the key, then recreate it with one value per name.
# Names never contain \ or " (the Add box rejects them), so they need no escaping.
function New-RegFileText([string]$RegPath, [string[]]$Names) {
    $lines = @('Windows Registry Editor Version 5.00', '', "[-$RegPath]", '')
    if ($Names.Count -gt 0) {
        $lines += "[$RegPath]"
        foreach ($n in $Names) { $lines += ('"{0}"="{0}"' -f $n) }
        $lines += ''
    }
    $lines -join "`r`n"
}

function Get-SavedExclusions {
    if (-not (Test-Path $PolicyKey)) { return @() }
    $k = Get-Item $PolicyKey
    @($k.GetValueNames() | ForEach-Object { [string]$k.GetValue($_) } | Where-Object { $_ } | Sort-Object -Unique)
}

function Get-OneDriveExe {
    $sid = [Diagnostics.Process]::GetCurrentProcess().SessionId
    $p = Get-Process OneDrive -ErrorAction SilentlyContinue | Where-Object { $_.SessionId -eq $sid -and $_.Path } | Select-Object -First 1 -ExpandProperty Path
    if ($p) { return $p }
    foreach ($c in "$env:ProgramFiles\Microsoft OneDrive\OneDrive.exe", "$env:LOCALAPPDATA\Microsoft\OneDrive\OneDrive.exe") {
        if (Test-Path $c) { return $c }
    }
}

function Save-Exclusions([string[]]$Names) {
    $file = Join-Path $env:TEMP 'OneDriveFolderExclusions.reg'
    [IO.File]::WriteAllText($file, (New-RegFileText $PolicyRegPath $Names), [Text.Encoding]::Unicode)
    try {
        $p = Start-Process reg.exe -Verb RunAs -Wait -PassThru -WindowStyle Hidden -ArgumentList 'import', "`"$file`""
        if ($p.ExitCode -eq 0) { return 'ok' } else { return 'failed' }
    } catch {
        return 'declined'   # admin prompt was cancelled
    } finally {
        Remove-Item -LiteralPath $file -ErrorAction SilentlyContinue
    }
}

# Older OneDrive versions don't know the folder policy and silently ignore it. Every OneDrive
# install ships its policy definitions (OneDrive.admx), so look for the policy name there.
# Returns $true / $false, or $null when it can't tell.
function Test-FolderPolicySupported {
    $exe = Get-OneDriveExe
    if (-not $exe) { return $null }
    $admx = Get-ChildItem -LiteralPath (Split-Path $exe) -Filter 'OneDrive.admx' -Recurse -Depth 2 -ErrorAction SilentlyContinue |
        Sort-Object { $_.Directory.Parent.Name -as [version] } -Descending | Select-Object -First 1
    if (-not $admx) { return $null }
    [bool](Select-String -LiteralPath $admx.FullName -Pattern 'EnableODIgnoreFolderListFromGPO' -SimpleMatch -Quiet)
}

function Restart-OneDrive {
    $exe = Get-OneDriveExe
    if (-not $exe) { return $false }
    $sid = [Diagnostics.Process]::GetCurrentProcess().SessionId
    $running = { Get-Process OneDrive -ErrorAction SilentlyContinue | Where-Object SessionId -eq $sid }
    if (& $running) {
        & $exe /shutdown
        $sw = [Diagnostics.Stopwatch]::StartNew()
        while ((& $running) -and $sw.Elapsed.TotalSeconds -lt 30) {
            Start-Sleep -Milliseconds 300
            [System.Windows.Forms.Application]::DoEvents()
        }
    }
    $isAdmin = ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)
    if ($isAdmin) {
        # OneDrive refuses to run as admin; let Explorer start it as the normal user.
        Start-Process explorer.exe -ArgumentList "`"$exe`""
    } else {
        Start-Process $exe -ArgumentList '/background'
    }
    return $true
}

# ---------------------------------------------------------------- window

$script:saved = Get-SavedExclusions

$form = New-Object System.Windows.Forms.Form
$form.Text = 'OneDrive Folder Exclusions'
$form.Font = New-Object System.Drawing.Font('Segoe UI', 10)
$form.StartPosition = 'CenterScreen'
$g = $form.CreateGraphics(); $scale = $g.DpiX / 96; $g.Dispose()
function Px([double]$n) { [int]($n * $scale) }
$form.ClientSize = New-Object System.Drawing.Size((Px 540), (Px 480))
$form.MinimumSize = New-Object System.Drawing.Size((Px 440), (Px 400))
try { $form.Icon = [System.Drawing.Icon]::ExtractAssociatedIcon((Get-OneDriveExe)) } catch {}

$root = New-Object System.Windows.Forms.TableLayoutPanel
$root.Dock = 'Fill'
$root.ColumnCount = 1
$root.Padding = New-Object System.Windows.Forms.Padding((Px 14))
[void]$root.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle([System.Windows.Forms.SizeType]::Percent, 100)))
$form.Controls.Add($root)

function Add-Row($control, [switch]$Fill) {
    $type = if ($Fill) { [System.Windows.Forms.SizeType]::Percent } else { [System.Windows.Forms.SizeType]::AutoSize }
    [void]$root.RowStyles.Add((New-Object System.Windows.Forms.RowStyle($type, 100)))
    $root.RowCount = $root.RowStyles.Count
    $root.Controls.Add($control, 0, $root.RowStyles.Count - 1)
}

function New-Button($text) {
    $b = New-Object System.Windows.Forms.Button
    $b.Text = $text
    $b.AutoSize = $true
    $b.Padding = New-Object System.Windows.Forms.Padding((Px 6), (Px 2), (Px 6), (Px 2))
    $b
}

$title = New-Object System.Windows.Forms.Label
$title.Text = 'Folders with these names are never uploaded to OneDrive'
$title.Font = New-Object System.Drawing.Font('Segoe UI Semibold', 11)
$title.AutoSize = $true
$title.Margin = New-Object System.Windows.Forms.Padding(0, 0, 0, (Px 4))
Add-Row $title

$note = New-Object System.Windows.Forms.Label
$note.Text = 'A name matches every folder with exactly that name, anywhere in your OneDrive (not case-sensitive). ' +
             'Only new uploads are blocked: files already in the cloud stay there.'
$note.ForeColor = [System.Drawing.Color]::DimGray
$note.AutoSize = $true
$note.Margin = New-Object System.Windows.Forms.Padding(0, 0, 0, (Px 10))
Add-Row $note

$warn = New-Object System.Windows.Forms.Label
$warn.Text = 'Your OneDrive version doesn''t support folder exclusions yet, so it will ignore this list. ' +
             'Update OneDrive (or Windows) first.'
$warn.ForeColor = [System.Drawing.Color]::Firebrick
$warn.AutoSize = $true
$warn.Margin = New-Object System.Windows.Forms.Padding(0, 0, 0, (Px 10))
$warn.Visible = ((Test-FolderPolicySupported) -eq $false)
Add-Row $warn

$list = New-Object System.Windows.Forms.ListBox
$list.Dock = 'Fill'
$list.IntegralHeight = $false
$list.Margin = New-Object System.Windows.Forms.Padding(0)
foreach ($n in $script:saved) { [void]$list.Items.Add($n) }
Add-Row $list -Fill

$btnRemove = New-Button 'Remove selected'
$btnRemove.Margin = New-Object System.Windows.Forms.Padding(0, (Px 6), 0, (Px 12))
Add-Row $btnRemove

$addLabel = New-Object System.Windows.Forms.Label
$addLabel.Text = 'Add a folder name:'
$addLabel.AutoSize = $true
Add-Row $addLabel

$addRow = New-Object System.Windows.Forms.TableLayoutPanel
$addRow.ColumnCount = 3
$addRow.RowCount = 1
$addRow.AutoSize = $true
$addRow.Dock = 'Fill'
$addRow.Margin = New-Object System.Windows.Forms.Padding(0, (Px 2), 0, (Px 12))
[void]$addRow.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle([System.Windows.Forms.SizeType]::Percent, 100)))
[void]$addRow.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle([System.Windows.Forms.SizeType]::AutoSize)))
[void]$addRow.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle([System.Windows.Forms.SizeType]::AutoSize)))
$txt = New-Object System.Windows.Forms.TextBox
$txt.Dock = 'Fill'
$txt.Margin = New-Object System.Windows.Forms.Padding(0, (Px 3), (Px 6), 0)
$btnBrowse = New-Button 'Browse...'
$btnAdd = New-Button 'Add'
$btnAdd.Margin = New-Object System.Windows.Forms.Padding((Px 6), 0, 0, 0)
$addRow.Controls.Add($txt, 0, 0)
$addRow.Controls.Add($btnBrowse, 1, 0)
$addRow.Controls.Add($btnAdd, 2, 0)
Add-Row $addRow

$footer = New-Object System.Windows.Forms.TableLayoutPanel
$footer.ColumnCount = 2
$footer.RowCount = 1
$footer.AutoSize = $true
$footer.Dock = 'Fill'
$footer.Margin = New-Object System.Windows.Forms.Padding(0)
[void]$footer.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle([System.Windows.Forms.SizeType]::Percent, 100)))
[void]$footer.ColumnStyles.Add((New-Object System.Windows.Forms.ColumnStyle([System.Windows.Forms.SizeType]::AutoSize)))
$status = New-Object System.Windows.Forms.Label
$status.AutoSize = $true
$status.Anchor = 'Left'
$btnSave = New-Button 'Save and restart OneDrive'
$footer.Controls.Add($status, 0, 0)
$footer.Controls.Add($btnSave, 1, 0)
Add-Row $footer

# Wrap the long labels to the window width.
$wrap = {
    $w = $root.ClientSize.Width - $root.Padding.Horizontal - 4
    foreach ($l in $title, $note, $warn) { $l.MaximumSize = New-Object System.Drawing.Size($w, 0) }
    $status.MaximumSize = New-Object System.Drawing.Size(($w - $btnSave.Width - 8), 0)
}
$form.Add_Load($wrap)
$form.Add_Resize($wrap)

# ---------------------------------------------------------------- behaviour

function Get-ListNames { @($list.Items | ForEach-Object { [string]$_ }) }

function Test-Dirty {
    $a = (Get-ListNames | Sort-Object) -join "`n"
    $b = ($script:saved | Sort-Object) -join "`n"
    return ($a -cne $b)
}

function Set-Status($text, $color = 'DimGray') {
    $status.Text = $text
    $status.ForeColor = [System.Drawing.Color]::FromName($color)
}

function Show-Summary {
    $c = $script:saved.Count
    if ($c -eq 0) { Set-Status 'No folders are excluded.' }
    elseif ($c -eq 1) { Set-Status '1 folder name is excluded.' }
    else { Set-Status "$c folder names are excluded." }
}

function Update-State {
    $dirty = Test-Dirty
    $btnSave.Enabled = $dirty
    $btnRemove.Enabled = $list.SelectedIndex -ge 0
    $btnAdd.Enabled = [bool]$txt.Text.Trim()
    if ($dirty) { Set-Status 'Unsaved changes' 'DarkOrange' }
    elseif ($status.Text -eq 'Unsaved changes') { Show-Summary }
}

$addAction = {
    $name = $txt.Text.Trim()
    if (-not $name) { return }
    if ($name.IndexOfAny([IO.Path]::GetInvalidFileNameChars()) -ge 0) {
        Set-Status 'A folder name can''t contain \ / : * ? " < > |' 'Firebrick'; return
    }
    if (Get-ListNames | Where-Object { $_ -ieq $name }) {
        Set-Status "'$name' is already on the list." 'Firebrick'; return
    }
    [void]$list.Items.Add($name)
    $txt.Clear()
    Update-State
}
$btnAdd.Add_Click($addAction)
$txt.Add_KeyDown({ param($ctl, $e) if ($e.KeyCode -eq 'Enter') { $e.SuppressKeyPress = $true; & $addAction } })
$txt.Add_TextChanged({ Update-State })

$btnBrowse.Add_Click({
    $dlg = New-Object System.Windows.Forms.FolderBrowserDialog
    $dlg.Description = 'Pick a folder. Its name will be excluded everywhere in OneDrive.'
    if ($env:OneDrive -and (Test-Path $env:OneDrive)) { $dlg.SelectedPath = $env:OneDrive }
    if ($dlg.ShowDialog($form) -eq 'OK') {
        $txt.Text = Split-Path $dlg.SelectedPath -Leaf
        $txt.Focus()
    }
})

$btnRemove.Add_Click({
    $name = [string]$list.SelectedItem
    if (-not $name) { return }
    if ($script:saved | Where-Object { $_ -ieq $name }) {
        $msg = "After you save, OneDrive will start uploading everything inside folders named '$name'. " +
               "That can fill up your OneDrive storage.`n`nRemove '$name' from the list?"
        $r = [System.Windows.Forms.MessageBox]::Show($form, $msg, 'Remove exclusion', 'YesNo', 'Warning')
        if ($r -ne 'Yes') { return }
    }
    $list.Items.Remove($list.SelectedItem)
    Update-State
})
$list.Add_SelectedIndexChanged({ Update-State })
$list.Add_KeyDown({ param($ctl, $e) if ($e.KeyCode -eq 'Delete') { $btnRemove.PerformClick() } })

$btnSave.Add_Click({
    $names = Get-ListNames
    Set-Status 'Waiting for admin permission...'
    $form.UseWaitCursor = $true
    $btnSave.Enabled = $false
    [System.Windows.Forms.Application]::DoEvents()
    try {
        $result = Save-Exclusions $names
        $script:saved = Get-SavedExclusions
        if (Test-Dirty) {
            if ($result -eq 'declined') { Set-Status 'Not saved: admin permission was declined.' 'Firebrick' }
            else { Set-Status 'Saving failed. Your changes are still listed; try Save again.' 'Firebrick' }
            return
        }
        Set-Status 'Restarting OneDrive...'
        [System.Windows.Forms.Application]::DoEvents()
        if (Restart-OneDrive) { Show-Summary; $status.Text = "Saved. OneDrive restarted. $($status.Text)"; $status.ForeColor = [System.Drawing.Color]::ForestGreen }
        else { Set-Status 'Saved, but OneDrive was not found. Restart OneDrive yourself to apply.' 'DarkOrange' }
    } finally {
        $form.UseWaitCursor = $false
        Update-State
    }
})

$form.Add_FormClosing({
    param($ctl, $e)
    if (-not (Test-Dirty)) { return }
    $r = [System.Windows.Forms.MessageBox]::Show($form, 'You have unsaved changes. Save them before closing?',
        'OneDrive Folder Exclusions', 'YesNoCancel', 'Question')
    if ($r -eq 'Cancel') { $e.Cancel = $true }
    elseif ($r -eq 'Yes') { $btnSave.PerformClick(); if (Test-Dirty) { $e.Cancel = $true } }
})

Show-Summary
Update-State
$form.ActiveControl = $txt
[void]$form.ShowDialog()
