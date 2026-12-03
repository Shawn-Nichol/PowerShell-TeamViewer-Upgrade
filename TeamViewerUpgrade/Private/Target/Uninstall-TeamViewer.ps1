function Uninstall-TeamViewer {
    # Runs the official uninstaller for each TeamViewer entry (MSI or EXE)
    param(
        [object[]]$Installed
    )

    foreach ($app in $Installed) {
        if ($app.WindowsInstaller -eq 1) {
            Start-Process -FilePath msiexec.exe -ArgumentList "/x $($app.PSChildName) /qn /norestart" -Wait
        }
        elseif ($app.UninstallString) {
            $uninstaller = ($app.UninstallString -replace '"', '').Trim()
            if ($uninstaller -match '^(.+?\.exe)') { $uninstaller = $Matches[1] }
            if (Test-Path -Path $uninstaller) {
                Start-Process -FilePath $uninstaller -ArgumentList '/S' -Wait
            }
        }
    }

    Start-Sleep -Seconds 10   # the uninstaller can exit before it finishes cleaning up
}
