function Backup-TeamViewerSetting {
    # Exports the TeamViewer registry settings (device ID, company assignment,
    # options) to .reg files in the given folder. Returns the files it created.
    param(
        [Parameter(Mandatory)]
        [string]$Folder
    )

    $keys = [ordered]@{
        'TeamViewer64.reg' = 'HKLM\SOFTWARE\TeamViewer'
        'TeamViewer32.reg' = 'HKLM\SOFTWARE\WOW6432Node\TeamViewer'
    }

    foreach ($fileName in $keys.Keys) {
        $key = $keys[$fileName]
        if (Test-Path -Path ('Registry::HKEY_LOCAL_MACHINE\' + $key.Substring(5))) {
            $file = Join-Path $Folder $fileName
            & reg.exe export $key $file /y /reg:64 2>&1 | Out-Null
            if ($LASTEXITCODE -eq 0 -and (Test-Path -Path $file)) { $file }
        }
    }
}
