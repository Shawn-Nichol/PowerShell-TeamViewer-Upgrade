function Install-TeamViewer {
    # Silently runs the installer and returns its exit code.
    # The installer file is NOT deleted here: the caller owns the folder it lives in.
    param(
        [Parameter(Mandatory)]
        [string]$InstallerFile
    )

    $install = Start-Process -FilePath $InstallerFile -ArgumentList '/S' -Wait -PassThru
    Start-Sleep -Seconds 5
    $install.ExitCode
}
