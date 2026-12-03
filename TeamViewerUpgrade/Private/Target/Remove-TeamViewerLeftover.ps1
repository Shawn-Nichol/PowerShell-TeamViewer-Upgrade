function Remove-TeamViewerLeftover {
    # Deletes the leftovers that block a clean install.
    # With -KeepSettings, the TeamViewer registry settings (device ID and
    # company assignment) are left in place.
    # Returns a note for anything that could not be removed.
    param(
        [switch]$KeepSettings
    )

    if (Get-Service -Name 'TeamViewer' -ErrorAction SilentlyContinue) {
        sc.exe delete TeamViewer | Out-Null
    }

    Get-TeamViewerInstall | ForEach-Object {
        Remove-Item -Path $_.PSPath -Recurse -Force -ErrorAction SilentlyContinue
    }

    $leftovers = @(
        "$env:ProgramFiles\TeamViewer",
        "${env:ProgramFiles(x86)}\TeamViewer"
    )
    if (-not $KeepSettings) {
        $leftovers += 'HKLM:\SOFTWARE\TeamViewer', 'HKLM:\SOFTWARE\WOW6432Node\TeamViewer'
    }

    foreach ($path in $leftovers) {
        if (Test-Path -Path $path) {
            Remove-Item -Path $path -Recurse -Force -ErrorAction SilentlyContinue
            if (Test-Path -Path $path) { "Could not fully remove $path." }
        }
    }
}
