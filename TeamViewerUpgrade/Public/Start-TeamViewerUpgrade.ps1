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
        Your TeamViewer custom configuration ID. Required to upgrade, unless
        -InstallerPath points to a custom .exe.

    .PARAMETER InstallerPath
        Use an installer you already downloaded (.exe or .msi) instead of
        downloading one. It is still checked for a valid TeamViewer signature.
        An .msi also needs -ConfigId.

    .PARAMETER AssignmentId
        Your TeamViewer assignment ID. With the MSI installer, assigns the device to
        your company silently, without the "Company assignment" prompt.

    .PARAMETER Remove
        Remove TeamViewer completely instead of upgrading it. No download is needed.

    .PARAMETER ComputerName
        One or more computers, separated by commas. Defaults to this computer.

    .PARAMETER Credential
        Admin account to use on remote computers.

    .PARAMETER Force
        Reinstall even if the computer is already on the same or newer version.

    .PARAMETER KeepSettings
        Keep the computer's TeamViewer ID, company assignment and options. The
        TeamViewer registry settings are backed up before the uninstall, not
        deleted, and put back if the uninstaller removed them.

    .EXAMPLE
        Start-TeamViewerUpgrade -ConfigId 1234 -ComputerName PC-01, PC-02

    .EXAMPLE
        Start-TeamViewerUpgrade -InstallerPath .\TeamViewer_Host_Setup_x64.exe -ComputerName PC-01, PC-02

    .EXAMPLE
        Start-TeamViewerUpgrade -InstallerPath .\TeamViewer_Host.msi -ConfigId 6f4sc3y -AssignmentId 0001ABC... -ComputerName PC-01
        Silent install and company assignment with no prompt on the remote computer.

    .EXAMPLE
        Start-TeamViewerUpgrade -Remove -ComputerName PC-01, PC-02 -WhatIf
    #>
    [CmdletBinding(SupportsShouldProcess, DefaultParameterSetName = 'Upgrade')]
    param(
        [Parameter(Mandatory, ParameterSetName = 'Upgrade')]
        [Parameter(ParameterSetName = 'UpgradeFromFile')]
        [ValidateNotNullOrEmpty()]
        [string]$ConfigId,

        [Parameter(Mandatory, ParameterSetName = 'UpgradeFromFile')]
        [ValidateScript({ Test-Path -Path $_ -PathType Leaf })]
        [string]$InstallerPath,

        [Parameter(ParameterSetName = 'Upgrade')]
        [Parameter(ParameterSetName = 'UpgradeFromFile')]
        [ValidateNotNullOrEmpty()]
        [string]$AssignmentId,

        [Parameter(Mandatory, ParameterSetName = 'Remove')]
        [switch]$Remove,

        [Parameter(ValueFromPipeline, ValueFromPipelineByPropertyName)]
        [Alias('CN', 'Name')]
        [ValidateNotNullOrEmpty()]
        [string[]]$ComputerName = $env:COMPUTERNAME,

        [System.Management.Automation.PSCredential]$Credential,

        [Parameter(ParameterSetName = 'Upgrade')]
        [Parameter(ParameterSetName = 'UpgradeFromFile')]
        [switch]$Force,

        [Parameter(ParameterSetName = 'Upgrade')]
        [Parameter(ParameterSetName = 'UpgradeFromFile')]
        [switch]$KeepSettings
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

        # Check option combinations before anything is downloaded or changed
        $isMsi = $InstallerPath -like '*.msi'
        if ($isMsi -and -not $ConfigId) {
            throw '-InstallerPath with an .msi also needs -ConfigId, so your custom settings are applied.'
        }
        if ($AssignmentId -and -not $isMsi) {
            throw ('-AssignmentId needs the TeamViewer Host MSI. Download TeamViewer_Host.msi from the ' +
                   'TeamViewer Management Console and pass it with -InstallerPath.')
        }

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
                $newVersion = Get-TeamViewerInstallerVersion -Path $installerFile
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
                    ConfigId      = $ConfigId
                    AssignmentId  = $AssignmentId
                    NewVersion    = $newVersion
                    Force         = $Force.IsPresent
                    KeepSettings  = $KeepSettings.IsPresent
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
