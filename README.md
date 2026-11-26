# PowerShell TeamViewer Upgrade

A PowerShell script that upgrades out-of-date TeamViewer installs on Windows computers. It fully removes the old version, cleans up the leftovers that block a new install, and silently installs a custom TeamViewer build.

## Why I Built It

Upgrading TeamViewer in place often fails. Old versions leave behind the Program Files folder and registry entries, and the new installer won't run cleanly until they are removed by hand. This script does the full uninstall, cleanup and reinstall the same way on every computer.

## How It Works

1. Downloads your custom TeamViewer installer once using your config ID and checks that it is signed by TeamViewer
2. For each computer, compares the installed version to the installer version and skips computers that are already up to date
3. Stops the TeamViewer service and processes
4. Runs the official uninstaller
5. Deletes the leftovers:
   - `C:\Program Files\TeamViewer` and `C:\Program Files (x86)\TeamViewer`
   - `HKLM\SOFTWARE\TeamViewer` and `HKLM\SOFTWARE\WOW6432Node\TeamViewer`
   - Leftover TeamViewer uninstall entries and the TeamViewer service
6. Silently installs the new version and confirms it installed

Remote computers get a copy of the installer, so they don't need internet access.

## Usage

Run PowerShell as an administrator.

Upgrade this computer:

```powershell
.\Start-TeamViewerUpgrade.ps1 -ConfigId 1234
```

Upgrade specific computers:

```powershell
.\Start-TeamViewerUpgrade.ps1 -ConfigId 1234 -ComputerName PC-01, PC-02
```

Upgrade a list of computers from a text file:

```powershell
.\Start-TeamViewerUpgrade.ps1 -ConfigId 1234 -ComputerList .\computers.txt
```

The text file has one computer name per line:

```
PC-01
PC-02
PC-03
```

Preview without changing anything:

```powershell
.\Start-TeamViewerUpgrade.ps1 -ConfigId 1234 -ComputerList .\computers.txt -WhatIf
```

## Parameters

| Parameter | Required | Description |
|---|---|---|
| `-ConfigId` | Yes | Your TeamViewer custom configuration ID |
| `-ComputerName` | No | One or more computer names. Defaults to this computer |
| `-ComputerList` | No | Text file with one computer name per line |
| `-Credential` | No | Admin account to use on remote computers |
| `-Force` | No | Reinstall even if the computer is already up to date |
| `-WhatIf` | No | Show what would happen without making changes |

## Output

A table with one row per computer:

| Column | Description |
|---|---|
| ComputerName | Target computer |
| Status | Upgraded, Up to date, Offline, Failed, Error, or WhatIf |
| PreviousVersion | Version before the upgrade |
| NewVersion | Version after the upgrade |
| Notes | Error details |

## Requirements

- Windows PowerShell 5.1
- Local admin rights on the target computers
- PowerShell Remoting (WinRM) enabled on remote computers

## Things to Know

- Deleting the TeamViewer registry keys can give a computer a new TeamViewer ID, so it may need to be reassigned in the TeamViewer Management Console.
- If you are connected to a computer through TeamViewer, running this on it will drop your connection.
- Test with `-WhatIf`, then on one computer, before running it on a full list.

## Technologies Used

- PowerShell
- PowerShell Remoting (WinRM)
- Windows Registry
- Silent installers
- Authenticode signature verification
