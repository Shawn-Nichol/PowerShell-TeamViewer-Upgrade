function Start-TeamViewerUpgrade {
    <#
    .SYNOPSIS
        Upgrades or removes TeamViewer on one or more computers.

    .DESCRIPTION
        Upgrade (default): downloads your custom TeamViewer installer once using your
        config ID, then on each computer stops TeamViewer, runs the official
        uninstaller, deletes the leftovers and silently installs the new version.

        Remove (-Remove): does the same full uninstall and cleanup, but does not
        install anything afterwards.

    .PARAMETER ConfigId
        Your TeamViewer custom configuration ID. Required to upgrade.

    .PARAMETER InstallerPath
        Use an installer you already downloaded instead of downloading one.
        It is still checked for a valid TeamViewer signature.

    .PARAMETER Remove
        Remove TeamViewer completely instead of upgrading it. No download is needed.

    .PARAMETER ComputerName
        One or more computers, separated by commas. Defaults to this computer.

    .PARAMETER Credential
        Admin account to use on remote computers.

    .PARAMETER Force
        Reinstall even if the computer is already on the same or newer version.

    .EXAMPLE
        Start-TeamViewerUpgrade -ConfigId 1234 -ComputerName PC-01, PC-02

    .EXAMPLE
        Start-TeamViewerUpgrade -InstallerPath .\TeamViewer_Host_Setup_x64.exe -ComputerName PC-01, PC-02

    .EXAMPLE
        Start-TeamViewerUpgrade -Remove -ComputerName PC-01, PC-02 -WhatIf
    #>
    [CmdletBinding(SupportsShouldProcess, DefaultParameterSetName = 'Upgrade')]
    param(
        [Parameter(Mandatory, ParameterSetName = 'Upgrade')]
        [ValidateNotNullOrEmpty()]
        [string]$ConfigId,

        [Parameter(Mandatory, ParameterSetName = 'UpgradeFromFile')]
        [ValidateScript({ Test-Path -Path $_ -PathType Leaf })]
        [string]$InstallerPath,

        [Parameter(Mandatory, ParameterSetName = 'Remove')]
        [switch]$Remove,

        [Parameter(ValueFromPipeline, ValueFromPipelineByPropertyName)]
        [Alias('CN', 'Name')]
        [ValidateNotNullOrEmpty()]
        [string[]]$ComputerName = $env:COMPUTERNAME,

        [System.Management.Automation.PSCredential]$Credential,

        [Parameter(ParameterSetName = 'Upgrade')]
        [Parameter(ParameterSetName = 'UpgradeFromFile')]
        [switch]$Force
    )

    begin {
        $computers = New-Object System.Collections.Generic.List[string]
    }

    process {
        # Accept "PC-01, PC-02" as separate names, and also "PC-01,PC-02" typed as one string
        foreach ($entry in ($ComputerName -split ',')) {
            $name = $entry.Trim()
            if ($name -and -not $computers.Contains($name)) {
                $computers.Add($name)
            }
        }
    }

    end {
        $action  = if ($Remove) { 'Remove' } else { 'Upgrade' }
        $preview = [bool]$WhatIfPreference

        $workFolder    = $null
        $installerFile = $null
        $newVersion    = $null

        try {
            if ($action -eq 'Upgrade') {
                # Get the installer once, into a brand-new folder, and reuse it for every computer
                $workFolder = New-TeamViewerWorkFolder
                if ($InstallerPath) {
                    $installerFile = Copy-TeamViewerInstaller -Path $InstallerPath -Folder $workFolder
                }
                else {
                    $installerFile = Save-TeamViewerInstaller -ConfigId $ConfigId -Folder $workFolder
                }
                $newVersion = (Get-Item -Path $installerFile).VersionInfo.ProductVersion
                Write-Host "Installer version: $newVersion`n" -ForegroundColor Cyan
            }

            foreach ($computer in $computers) {
                Write-Host "=== $computer ===" -ForegroundColor Yellow

                # -WhatIf gets a preview row from each computer; -Confirm asks per computer
                if (-not $preview -and -not $PSCmdlet.ShouldProcess($computer, "$action TeamViewer")) {
                    continue
                }

                $targetParams = @{
                    Action        = $action
                    InstallerFile = $installerFile
                    NewVersion    = $newVersion
                    Force         = $Force.IsPresent
                    Preview       = $preview
                }

                Invoke-TeamViewerOnComputer -ComputerName $computer -TargetParams $targetParams `
                    -InstallerPath $installerFile -Credential $Credential
            }
        }
        finally {
            # Delete this run's download folder, and only that folder
            if ($workFolder -and (Test-Path -Path $workFolder)) {
                Remove-Item -Path $workFolder -Recurse -Force -ErrorAction SilentlyContinue -WhatIf:$false -Confirm:$false
            }
        }
    }
}
