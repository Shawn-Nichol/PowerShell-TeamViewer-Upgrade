function New-TeamViewerWorkFolder {
    # Creates a new, empty folder for this run, e.g.
    #   %TEMP%\TeamViewerUpgrade_3f2a9c...\
    # The GUID makes the name unique, so files left behind by earlier runs or
    # other downloads (TeamViewer_Setup (1).exe, half-finished downloads, etc.)
    # can never be picked up by mistake.
    [CmdletBinding()]
    param()

    $baseFolder = if ($env:TEMP) { $env:TEMP } else { Join-Path $env:SystemRoot 'Temp' }
    $path = Join-Path $baseFolder ('TeamViewerUpgrade_{0}' -f [guid]::NewGuid().ToString('N'))

    New-Item -Path $path -ItemType Directory -Force -WhatIf:$false -Confirm:$false | Out-Null
    $path
}
