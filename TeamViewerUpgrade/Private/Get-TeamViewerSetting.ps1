function Get-TeamViewerSetting {
    # Gets the config ID, assignment ID and Conditional Access servers.
    #
    # You can save one config ID per named config (OnAir, Office). Pick one with
    # -Config; if you don't, you are asked which one to use. The assignment ID
    # and Conditional Access servers are shared by all configs.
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

        # OnAir or Office (checked by Start-TeamViewerUpgrade)
        [string]$Config,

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

    # --- Config ID, one per named config ---
    $configIds = [ordered]@{}
    if ($savedNames -contains 'ConfigIds' -and $saved.ConfigIds) {
        foreach ($p in $saved.ConfigIds.PSObject.Properties) {
            if ($p.Value) { $configIds[$p.Name] = [string]$p.Value }
        }
    }

    if (-not $ConfigId -and $NeedConfigId) {
        # Which config? Ask rather than guess, so the wrong build is never installed
        while (-not $Config) {
            $answer = (Read-Host 'Which TeamViewer config? (OnAir / Office)') -replace '[\s-]', ''
            $match  = @('OnAir', 'Office') | Where-Object { $_ -eq $answer }
            if ($match) { $Config = $match } else { Write-Host 'Type OnAir or Office.' -ForegroundColor Yellow }
        }

        if ($configIds.Contains($Config)) {
            $ConfigId = $configIds[$Config]
        }
        else {
            $ConfigId = (Read-Host "TeamViewer config ID for $Config").Trim()
            if (-not $ConfigId) { throw 'A config ID is needed to download the installer.' }
            $configIds[$Config] = $ConfigId
            $changed = $true
        }
        Write-Host "Using the $Config config.`n" -ForegroundColor Cyan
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
                ConfigIds                = $configIds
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
