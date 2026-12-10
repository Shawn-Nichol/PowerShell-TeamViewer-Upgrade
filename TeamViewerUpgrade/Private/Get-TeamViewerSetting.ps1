function Get-TeamViewerSetting {
    # Gets the config ID, assignment ID and Conditional Access servers.
    #
    # For each value, in order:
    #   1. The value passed on the command line
    #   2. The value saved in your local settings file
    #   3. A prompt, if it is still missing
    #
    # The settings file lives in your Windows profile, outside this repo, so it
    # can't be committed by accident:
    #   %LOCALAPPDATA%\TeamViewerUpgrade\settings.json
    # The assignment ID is encrypted with Windows DPAPI, so only your account on
    # this computer can read it. Delete the file to be asked for the values again.
    [CmdletBinding()]
    param(
        [string]$ConfigId,
        [string]$AssignmentId,
        [string[]]$ConditionalAccessServers,

        # Only ask for a config ID when the installer needs one
        [switch]$NeedConfigId,

        [string]$Path = (Join-Path $env:LOCALAPPDATA 'TeamViewerUpgrade\settings.json')
    )

    $saved = $null
    if (Test-Path -Path $Path) {
        try {
            $saved = Get-Content -Path $Path -Raw | ConvertFrom-Json -ErrorAction Stop
        }
        catch {
            Write-Warning "Could not read $Path. You'll be asked for the values again."
        }
    }
    $savedNames = if ($saved) { @($saved.PSObject.Properties.Name) } else { @() }
    $changed    = $false

    # --- Config ID ---
    if (-not $ConfigId -and $savedNames -contains 'ConfigId' -and $saved.ConfigId) {
        $ConfigId = $saved.ConfigId
    }
    if (-not $ConfigId -and $NeedConfigId) {
        $ConfigId = (Read-Host 'TeamViewer config ID').Trim()
        if (-not $ConfigId) { throw 'A config ID is needed to download the installer.' }
        $changed = $true
    }

    # --- Assignment ID (saved encrypted; saved as empty means "don't assign") ---
    $haveAssignment = [bool]$AssignmentId
    if (-not $haveAssignment -and $savedNames -contains 'AssignmentId') {
        $haveAssignment = $true
        if ($saved.AssignmentId) {
            try {
                $secure       = ConvertTo-SecureString -String $saved.AssignmentId -ErrorAction Stop
                $AssignmentId = [System.Net.NetworkCredential]::new('', $secure).Password
            }
            catch {
                Write-Warning 'The saved assignment ID could not be read. It may have been saved by another user or on another computer.'
                $haveAssignment = $false
            }
        }
    }
    if (-not $haveAssignment) {
        $secure       = Read-Host 'TeamViewer assignment ID (input is hidden, press Enter to skip)' -AsSecureString
        $AssignmentId = [System.Net.NetworkCredential]::new('', $secure).Password.Trim()
        $changed      = $true
    }

    # --- Conditional Access servers (saved as an empty list means "none") ---
    if (-not $ConditionalAccessServers) {
        if ($savedNames -contains 'ConditionalAccessServers') {
            $ConditionalAccessServers = @($saved.ConditionalAccessServers | Where-Object { $_ })
        }
        else {
            $answer = Read-Host 'Conditional Access servers, separated by commas (press Enter for none)'
            $ConditionalAccessServers = @($answer -split ',' | ForEach-Object { $_.Trim() } | Where-Object { $_ })
            $changed = $true
        }
    }

    # --- Offer to save anything that was typed in ---
    if ($changed) {
        $answer = Read-Host "Save these values to $Path for next time? (Y/n)"
        if ($answer -notmatch '^\s*n') {
            $folder = Split-Path -Path $Path -Parent
            if (-not (Test-Path -Path $folder)) {
                New-Item -Path $folder -ItemType Directory -Force -WhatIf:$false -Confirm:$false | Out-Null
            }

            $encrypted = ''
            if ($AssignmentId) {
                $encrypted = ConvertTo-SecureString -String $AssignmentId -AsPlainText -Force | ConvertFrom-SecureString
            }

            [ordered]@{
                ConfigId                 = [string]$ConfigId
                AssignmentId             = $encrypted
                ConditionalAccessServers = @($ConditionalAccessServers)
            } | ConvertTo-Json | Set-Content -Path $Path -Encoding UTF8 -WhatIf:$false -Confirm:$false

            Write-Host "Saved to $Path. Delete this file to be asked again.`n" -ForegroundColor Cyan
        }
    }

    [PSCustomObject]@{
        ConfigId                 = $ConfigId
        AssignmentId             = $AssignmentId
        ConditionalAccessServers = @($ConditionalAccessServers)
    }
}
