function Install-TeamViewer {
    # Silently runs the installer and returns its exit code.
    #   .msi : msiexec /qn with CUSTOMCONFIGID and ASSIGNMENTID, which assigns the
    #          device to your company without the "Company assignment" prompt
    #   .exe : /S (the custom EXE shows the assignment prompt on first launch)
    # The installer file is NOT deleted here: the caller owns the folder it lives in.
    param(
        [Parameter(Mandatory)]
        [string]$InstallerFile,

        [string]$ConfigId,
        [string]$AssignmentId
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
    $install.ExitCode
}
