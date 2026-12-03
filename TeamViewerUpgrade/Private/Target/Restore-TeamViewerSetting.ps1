function Restore-TeamViewerSetting {
    # Imports .reg files made by Backup-TeamViewerSetting.
    # Returns a note for any file that could not be imported.
    param(
        [string[]]$File
    )

    foreach ($path in $File) {
        & reg.exe import $path /reg:64 2>&1 | Out-Null
        if ($LASTEXITCODE -ne 0) { "Could not restore settings from $(Split-Path -Path $path -Leaf)." }
    }
}
