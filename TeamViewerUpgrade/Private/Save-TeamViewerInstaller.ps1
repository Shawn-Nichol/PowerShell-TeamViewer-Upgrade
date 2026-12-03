function Save-TeamViewerInstaller {
    # Downloads the custom installer into the given folder, checks that it is
    # signed by TeamViewer, and returns the full path to the file.
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$ConfigId,

        [Parameter(Mandatory)]
        [string]$Folder
    )

    $url         = $script:DownloadUrl -replace '\{ConfigId\}', [uri]::EscapeDataString($ConfigId)
    $destination = Join-Path $Folder (Split-Path -Path ([uri]$url).AbsolutePath -Leaf)

    Write-Host "Downloading TeamViewer installer from $url" -ForegroundColor Cyan
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    try {
        Invoke-WebRequest -Uri $url -OutFile $destination -UseBasicParsing `
            -UserAgent 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)' -ErrorAction Stop
    }
    catch {
        throw ("Could not download the installer: $($_.Exception.Message) " +
               'Check the config ID, or download the installer in a browser and use -InstallerPath.')
    }

    try {
        Assert-TeamViewerSignature -Path $destination
    }
    catch {
        throw ("$($_.Exception.Message) The download link may have returned a web page. " +
               'Check the config ID, or download the installer in a browser and use -InstallerPath.')
    }

    $destination
}
