function Install-TeamViewer {
    # Silently runs the installer and returns its exit code.
    #   .msi : msiexec /qn with CUSTOMCONFIGID and ASSIGNMENTID, which assigns the
    #          device to your company without the "Company assignment" prompt
    #   .exe : /S, then "TeamViewer.exe assignment --id" to assign the device
    #          without the prompt (the EXE can't take ASSIGNMENTID during install)
    # The installer file is NOT deleted here: the caller owns the folder it lives in.
    param(
        [Parameter(Mandatory)]
        [string]$InstallerFile,

        [string]$ConfigId,
        [string]$AssignmentId,

        [string[]]$ConditionalAccessServers
    )

    if ($InstallerFile -like '*.msi') {
        $msiArgs = @('/i', "`"$InstallerFile`"", '/qn', '/norestart')
        if ($ConfigId)     { $msiArgs += "CUSTOMCONFIGID=$ConfigId" }
        if ($AssignmentId) { $msiArgs += "ASSIGNMENTID=$AssignmentId" }
        $install = Start-Process -FilePath msiexec.exe -ArgumentList $msiArgs -Wait -PassThru
    }
    else {
        $install = Start-Process -FilePath $InstallerFile -ArgumentList '/S' -Wait -PassThru
    }

    Start-Sleep -Seconds 5

    # Conditional Access servers: set after install and before assignment,
    # the same order as TeamViewer's deployment batch files
    if ($ConditionalAccessServers -and $install.ExitCode -in 0, 3010, 1641) {
        Set-TeamViewerConditionalAccess -Server $ConditionalAccessServers
    }

    # EXE installs: assign the device afterwards, the same way TeamViewer's own
    # deployment scripts do. MSI installs were already assigned by ASSIGNMENTID.
    if ($AssignmentId -and $InstallerFile -notlike '*.msi' -and $install.ExitCode -eq 0) {
        $tvExe = @("${env:ProgramFiles(x86)}\TeamViewer\TeamViewer.exe",
                   "$env:ProgramFiles\TeamViewer\TeamViewer.exe") |
                 Where-Object { Test-Path $_ } | Select-Object -First 1

        # Wait up to 60 seconds for the TeamViewer service to start
        for ($i = 0; $i -lt 12; $i++) {
            if ((Get-Service -Name TeamViewer -ErrorAction SilentlyContinue).Status -eq 'Running') { break }
            Start-Sleep -Seconds 5
        }

        if ($tvExe) {
            $assign = Start-Process -FilePath $tvExe -Wait -PassThru -WindowStyle Hidden `
                -ArgumentList 'assignment', '--id', $AssignmentId, '--retries=3', '--timeout=120'
            if ($assign.ExitCode -ne 0) {
                Write-Warning "TeamViewer assignment failed with exit code $($assign.ExitCode)."
            }
        }
        else {
            Write-Warning 'TeamViewer.exe not found, so the device was not assigned.'
        }
    }

    $install.ExitCode
}
