# PowerShell TeamViewer Upgrade

A PowerShell module that upgrades or removes TeamViewer on Windows computers. It fully removes the old version, cleans up the leftovers that block a new install, and silently installs a custom TeamViewer build.

## Why I Built It

Upgrading TeamViewer in place often fails. Old versions leave behind the Program Files folder and registry entries, and the new installer won't run cleanly until they are removed by hand. This module does the full uninstall, cleanup and reinstall the same way on every computer.

## How It Works

1. Downloads your custom TeamViewer Host installer once using your config ID (or copies one you already downloaded), into a new folder created just for this run, and checks that it is signed by TeamViewer
2. For each computer, compares the installed version to the installer version and skips computers that are already up to date
3. Stops the TeamViewer service and processes
4. Runs the official uninstaller
5. Deletes the leftovers:
   - `C:\Program Files\TeamViewer` and `C:\Program Files (x86)\TeamViewer`
   - `HKLM\SOFTWARE\TeamViewer` and `HKLM\SOFTWARE\WOW6432Node\TeamViewer`
   - Leftover TeamViewer uninstall entries and the TeamViewer service
6. Silently installs the new version and confirms it installed (skipped with `-Remove`)
7. Writes your Conditional Access servers to the registry, if you use them
8. Assigns the computer to your company with your assignment ID, so no one has to click "Allow" on the computer
9. Deletes the run's download folder

Remote computers get a copy of the installer, so they don't need internet access.

### Download handling

Each run downloads into its own new folder, for example `%TEMP%\TeamViewerUpgrade_3f2a9c...\TeamViewer_Setup.exe`. The script never looks in your Downloads folder and never searches for an existing installer by name, so older copies such as `TeamViewer_Setup (1).exe` or a half-finished download can't be picked up by mistake. The installer it runs is always the file it just downloaded and verified. Remote computers get their own uniquely named folder under `C:\Windows\Temp`, and both folders are deleted when the run finishes.

### Private values stay on your computer

Your config IDs, assignment ID and Conditional Access servers are never stored in this repo. The first time you run the script it asks for any value it doesn't have and offers to save it to:

```
%LOCALAPPDATA%\TeamViewerUpgrade\settings.json
```

That file is in your Windows profile, not in the repo folder, so it can't be committed by accident. The assignment ID is encrypted with Windows DPAPI, so only your Windows account on that computer can read it. After that, the script reads the values from the file and doesn't ask again. Any value you pass on the command line is used instead of the saved one.

You can save two config IDs, one for each TeamViewer build you deploy: `OnAir` and `Office`. Choose one with `-Config`. If you leave it out, the script asks which one to use, so the wrong build is never installed by accident. The first time you use each config, the script asks for its config ID. The assignment ID and Conditional Access servers are shared by both.

To change the saved values, delete the file and run the script again.

## Project Structure

```
PowerShell-TeamViewer-Upgrade/
├── Start-TeamViewerUpgrade.ps1          # Entry script: loads the module, shows a table
└── TeamViewerUpgrade/
    ├── TeamViewerUpgrade.psd1           # Module manifest
    ├── TeamViewerUpgrade.psm1           # Loads the function files
    ├── Public/
    │   └── Start-TeamViewerUpgrade.ps1  # The command you run
    └── Private/
        ├── New-TeamViewerWorkFolder.ps1         # Unique download folder per run
        ├── Save-TeamViewerInstaller.ps1         # Download with -ConfigId
        ├── Copy-TeamViewerInstaller.ps1         # Use a file with -InstallerPath
        ├── Assert-TeamViewerSignature.ps1       # Checks the TeamViewer signature
        ├── Get-TeamViewerInstallerVersion.ps1   # Version of an .exe or .msi
        ├── Invoke-TeamViewerOnComputer.ps1      # Local or remote session handling
        ├── Import-TeamViewerTargetFunction.ps1  # Sends Target functions to remote computers
        ├── New-TeamViewerResult.ps1             # Result row for Offline / Error
        ├── Get-TeamViewerSetting.ps1            # Local settings file and prompts
        └── Target/                              # Runs ON the target computer
            ├── Invoke-TeamViewerTarget.ps1      # Step-by-step upgrade or removal
            ├── Get-TeamViewerInstall.ps1
            ├── Stop-TeamViewer.ps1
            ├── Uninstall-TeamViewer.ps1
            ├── Remove-TeamViewerLeftover.ps1
            ├── Backup-TeamViewerSetting.ps1     # -KeepSettings: export registry settings
            ├── Restore-TeamViewerSetting.ps1    # -KeepSettings: import them back
            ├── Set-TeamViewerConditionalAccess.ps1  # Conditional Access registry values
            └── Install-TeamViewer.ps1               # Install, then assign to your company
```

## Usage

Run PowerShell as an administrator.

Upgrade this computer with the office build (the first run asks for your values and offers to save them):

```powershell
.\Start-TeamViewerUpgrade.ps1 -Config Office
```

Upgrade several computers (separate names with commas):

```powershell
.\Start-TeamViewerUpgrade.ps1 -ComputerName PC-01, PC-02, PC-03
```

Upgrade every computer in a text file (one name per line) with the on-air build:

```powershell
.\Start-TeamViewerUpgrade.ps1 -Config OnAir -ComputerName (Get-Content .\computers.txt)
```

Use an installer you already downloaded (it is still checked for a TeamViewer signature):

```powershell
.\Start-TeamViewerUpgrade.ps1 -InstallerPath .\TeamViewer_Host_Setup_x64.exe -ComputerName PC-01, PC-02
```

Use the TeamViewer Host MSI instead of the EXE:

```powershell
.\Start-TeamViewerUpgrade.ps1 -InstallerPath .\TeamViewer_Host.msi -ComputerName PC-01, PC-02
```

Keep each computer's TeamViewer ID and company assignment (skips deleting the TeamViewer registry settings):

```powershell
.\Start-TeamViewerUpgrade.ps1 -ComputerName PC-01, PC-02 -KeepSettings
```

Remove TeamViewer completely, without reinstalling:

```powershell
.\Start-TeamViewerUpgrade.ps1 -Remove -ComputerName PC-01, PC-02
```

Preview without changing anything:

```powershell
.\Start-TeamViewerUpgrade.ps1 -ConfigId 1234 -ComputerName PC-01, PC-02 -WhatIf
```

Use it as a module (results are objects, so you can export them):

```powershell
Import-Module .\TeamViewerUpgrade
Start-TeamViewerUpgrade -ConfigId 1234 -ComputerName PC-01, PC-02 |
    Export-Csv .\TeamViewerResults.csv -NoTypeInformation
```

## Parameters

| Parameter | Required | Description |
|---|---|---|
| `-Config` | No | `OnAir` or `Office`: which saved config ID to use. Asked for if left out |
| `-ConfigId` | No | A config ID to use instead of a saved one |
| `-InstallerPath` | No | Use an installer you already downloaded (`.exe` or `.msi`) |
| `-AssignmentId` | No | Assigns the device to your company silently. Read from your settings file, or asked for |
| `-ConditionalAccessServers` | No | Conditional Access servers for the registry. Read from your settings file, or asked for |
| `-Remove` | No | Remove TeamViewer completely instead of upgrading. No download is needed |
| `-ComputerName` | No | One or more computer names, separated by commas. Defaults to this computer |
| `-Credential` | No | Admin account to use on remote computers |
| `-Force` | No | Reinstall even if the computer is already up to date |
| `-KeepSettings` | No | Keep the TeamViewer ID, company assignment and options. The registry settings are backed up first and not deleted |
| `-WhatIf` | No | Show what would happen without making changes |
| `-Confirm` | No | Ask before changing each computer |

## Output

A table with one row per computer:

| Column | Description |
|---|---|
| ComputerName | Target computer |
| Status | Upgraded, Removed, Up to date, Not installed, Offline, Failed, Error, or WhatIf |
| PreviousVersion | Version before the change |
| NewVersion | Version after the upgrade |
| Notes | Error details |

## Requirements

- Windows PowerShell 5.1
- Local admin rights on the target computers
- PowerShell Remoting (WinRM) enabled on remote computers

## Things to Know

- Without an assignment ID, the custom installer shows a **Company assignment** prompt ("Allow and finish") on the remote computer the first time TeamViewer starts. With one, the computer is assigned silently.
- Treat your assignment ID like a password: anyone who has it can add computers to your company's TeamViewer account.
- Deleting the TeamViewer registry keys can give a computer a new TeamViewer ID, so it may need to be reassigned in the TeamViewer Management Console. Use `-KeepSettings` to keep them.
- With `-KeepSettings`, the settings backup is saved in the run's temporary folder on each computer and deleted when the run finishes.
- If you are connected to a computer through TeamViewer, upgrading or removing it will drop your connection.
- Test with `-WhatIf`, then on one computer, before running it on a full list.

## Technologies Used

- PowerShell modules
- PowerShell Remoting (WinRM)
- Windows Registry
- Silent installers
- Authenticode signature verification
