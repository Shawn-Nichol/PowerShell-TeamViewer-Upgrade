function Invoke-TeamViewerTarget {
    # The work done ON the target computer, step by step.
    # Returns one result row for this computer.
    param(
        [ValidateSet('Upgrade', 'Remove')]
        [string]$Action = 'Upgrade',

        [string]$InstallerFile,
        [string]$ConfigId,
        [string]$AssignmentId,
        [string[]]$ConditionalAccessServers,
        [string]$NewVersion,
        [bool]$Force,
        [bool]$KeepSettings,
        [bool]$Preview
    )

    $installed  = @(Get-TeamViewerInstall)
    $oldVersion = ($installed | ForEach-Object { $_.DisplayVersion } | Select-Object -Unique) -join '; '

    $result = [ordered]@{
        ComputerName    = $env:COMPUTERNAME
        Status          = ''
        PreviousVersion = $oldVersion
        NewVersion      = ''
        Notes           = ''
    }

    # 1. Decide whether there is anything to do
    if ($Action -eq 'Remove' -and $installed.Count -eq 0) {
        $result.Status = 'Not installed'
        return [PSCustomObject]$result
    }

    if ($Action -eq 'Upgrade') {
        $upToDate = $installed | Where-Object {
            try { [version]$_.DisplayVersion -ge [version]$NewVersion } catch { $false }
        }
        if ($upToDate -and -not $Force) {
            $result.Status = 'Up to date'
            return [PSCustomObject]$result
        }
    }

    if ($Preview) {
        $result.Status = 'WhatIf'
        $result.Notes  = switch ($Action) {
            'Remove'  { "Would remove TeamViewer $oldVersion" }
            'Upgrade' {
                $text = if ($oldVersion) { "Would replace '$oldVersion' with $NewVersion" }
                        else             { "Would install $NewVersion" }
                if ($KeepSettings) { "$text, keeping the TeamViewer ID and settings" } else { $text }
            }
        }
        return [PSCustomObject]$result
    }

    # 2. Keep settings: back up the TeamViewer registry settings first.
    #    The backup goes in the installer's own folder, which is deleted after the run.
    $settingsBackup = @()
    $keep = $KeepSettings -and $Action -eq 'Upgrade'
    if ($keep) {
        $settingsBackup = @(Backup-TeamViewerSetting -Folder (Split-Path -Path $InstallerFile -Parent))
    }

    # 3. Stop TeamViewer
    Stop-TeamViewer

    # 4. Run the official uninstaller
    Uninstall-TeamViewer -Installed $installed

    # 5. Remove leftovers that block the new install
    $notes = @(Remove-TeamViewerLeftover -KeepSettings:$keep)

    # 6. Keep settings: put them back if the uninstaller removed them
    if ($keep) {
        if (-not $settingsBackup) {
            $notes += 'No TeamViewer settings found to keep.'
        }
        elseif (-not (Test-Path -Path 'HKLM:\SOFTWARE\TeamViewer')) {
            $notes += @(Restore-TeamViewerSetting -File $settingsBackup)
        }
    }
    if ($notes) { $result.Notes = $notes -join ' ' }

    # 7a. Remove only: confirm it is gone
    if ($Action -eq 'Remove') {
        if (Get-TeamViewerInstall) {
            $result.Status = 'Failed'
            $result.Notes  = ("TeamViewer is still listed as installed. " + $result.Notes).Trim()
        }
        else {
            $result.Status = 'Removed'
        }
        return [PSCustomObject]$result
    }

    # 7b. Upgrade: install the new version and confirm it installed
    $exitCode   = Install-TeamViewer -InstallerFile $InstallerFile -ConfigId $ConfigId -AssignmentId $AssignmentId `
                      -ConditionalAccessServers $ConditionalAccessServers
    $newInstall = Get-TeamViewerInstall | Select-Object -First 1
    $result.NewVersion = $newInstall.DisplayVersion

    # 0 = success; 3010 / 1641 = MSI success, restart needed / started
    if ($exitCode -in 0, 3010, 1641 -and $newInstall) {
        $result.Status = 'Upgraded'
        if ($exitCode -ne 0) { $result.Notes = ("Restart required. " + $result.Notes).Trim() }
    }
    else {
        $result.Status = 'Failed'
        $result.Notes  = ("Installer exit code $exitCode. " + $result.Notes).Trim()
    }

    [PSCustomObject]$result
}
