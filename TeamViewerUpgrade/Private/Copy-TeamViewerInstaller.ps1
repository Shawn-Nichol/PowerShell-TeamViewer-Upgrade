function Copy-TeamViewerInstaller {
    # Copies an installer you already downloaded into this run's folder,
    # checks its signature, and returns the path to the copy.
    # The run then uses only the checked copy, and your original is left alone.
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Path,

        [Parameter(Mandatory)]
        [string]$Folder
    )

    $source      = (Resolve-Path -Path $Path).ProviderPath
    $destination = Join-Path $Folder (Split-Path -Path $source -Leaf)

    Write-Host "Using installer: $source" -ForegroundColor Cyan
    Copy-Item -Path $source -Destination $destination -Force -WhatIf:$false -Confirm:$false

    Assert-TeamViewerSignature -Path $destination
    $destination
}
