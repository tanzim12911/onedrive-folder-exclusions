# OneDrive Folder Exclusions

Stop OneDrive from uploading specific folders, without moving them out of Documents.

![The OneDrive Folder Exclusions window](docs/screenshot.png)

OneDrive's PC folder backup uploads everything in Documents, Desktop and Pictures. That's a problem when a game keeps 20 GB of mods in `Documents\Euro Truck Simulator 2`, or a project has a huge `node_modules` folder. The OneDrive app can't skip a single folder: **Choose folders** also removes the folder from your PC, and moving it out of Documents breaks the game.

OneDrive does have a hidden setting for this: the policy *Exclude specific kinds of folders from being uploaded*. This app is a small window for that setting. Type a folder name and save. The folder stays where it is and keeps working, but OneDrive never uploads it.

## Install

1. On this page, click **Code → Download ZIP**, then extract the ZIP.
2. In the extracted folder, right-click **Install.ps1** and choose **Run with PowerShell**.
   If PowerShell asks about the execution policy or about running the script, answer **Y** (or **R**) and press Enter. This applies only to that one window.
3. Open **OneDrive Folder Exclusions** from the Start menu or your Desktop.

The installer copies the app to `%LOCALAPPDATA%\Programs\OneDrive Folder Exclusions` and adds the shortcuts. Installing doesn't need admin rights and doesn't change anything in OneDrive.

## Use

1. Type a folder name (or click **Browse...** and pick the folder), then click **Add**.
2. Click **Save and restart OneDrive**. Windows asks for admin permission, because this is a PC-wide OneDrive setting. The prompt says *Registry Console Tool* (Microsoft Windows). OneDrive then restarts and skips those folders from now on.

To stop excluding a folder, select it, click **Remove selected**, and save. OneDrive will then upload it.

OneDrive marks files in an excluded folder as *Excluded (not synced)*.

## Good to know

- **Names match everywhere.** Excluding `Euro Truck Simulator 2` skips every folder with exactly that name, anywhere in your OneDrive. Matching ignores upper and lower case, and wildcards aren't supported. Avoid generic names like `mod` or `data`, which would catch many unrelated folders.
- **Only new uploads are blocked.** Files that were already uploaded stay in OneDrive and keep using space. To remove them from the cloud:
  1. Move the folder out of OneDrive, for example to `C:\Temp`.
  2. Wait until OneDrive says it's up to date.
  3. Move the folder back.
  4. Empty the recycle bin on onedrive.com. Deleted files count against your storage until you do.
- **Everything inside is skipped**, including things you may want backed up, such as game saves in the same folder.
- **You need a recent OneDrive.** Older versions don't have this setting and ignore the list. If yours is too old, the app shows a warning. OneDrive updates itself, so most PCs already have it.
- **Works on Windows 10 and 11, Home or Pro.** You don't need the Group Policy Editor.
- **On a work or school PC,** your IT department may manage this setting and overwrite your list.

## How it works

The app manages one registry key, which is the same thing Group Policy would write:

```
HKEY_LOCAL_MACHINE\SOFTWARE\Policies\Microsoft\OneDrive\EnableODIgnoreFolderListFromGPO
    "Euro Truck Simulator 2" = "Euro Truck Simulator 2"
```

Each excluded folder name is one string value. OneDrive reads this key when it starts, so the app restarts OneDrive after saving.

To save, the app writes a temporary `.reg` file and imports it with Windows' own `reg.exe`. It then restarts OneDrive using OneDrive's own `/shutdown` command. The whole app is one readable PowerShell script, [`OneDriveFolderExclusions.ps1`](OneDriveFolderExclusions.ps1). It contains no encoded commands and downloads nothing.

You can also set this without the app. Run the following in a Command Prompt opened as administrator, then restart OneDrive:

```
reg add "HKLM\SOFTWARE\Policies\Microsoft\OneDrive\EnableODIgnoreFolderListFromGPO" /v "Euro Truck Simulator 2" /d "Euro Truck Simulator 2" /f
```

## Uninstall

Right-click **Uninstall.ps1** and choose **Run with PowerShell**. It removes the app and its shortcuts, then asks whether to remove your exclusions too. If you answer no, OneDrive keeps skipping those folders.

## Troubleshooting

- **A folder still uploads.** The name must match the folder's name exactly. Check that you clicked **Save and restart OneDrive**, and look for the "doesn't support folder exclusions" warning in the app.
- **The shortcut opens and closes immediately.** Run `Install.ps1` again. On work or school PCs, PowerShell scripts may be blocked by IT policy.

## License

[MIT](LICENSE). This project is not affiliated with or endorsed by Microsoft. OneDrive is a trademark of Microsoft Corporation.
