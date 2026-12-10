function Set-TeamViewerConditionalAccess {
    # Writes the Conditional Access servers TeamViewer must connect through to
    # the 64-bit and 32-bit TeamViewer registry keys (ConditionalAccessServers,
    # REG_MULTI_SZ). Same values as "reg add ... /t REG_MULTI_SZ".
    param(
        [Parameter(Mandatory)]
        [string[]]$Server
    )

    foreach ($key in 'HKLM:\SOFTWARE\TeamViewer', 'HKLM:\SOFTWARE\WOW6432Node\TeamViewer') {
        if (-not (Test-Path -Path $key)) {
            New-Item -Path $key -Force | Out-Null
        }
        New-ItemProperty -Path $key -Name 'ConditionalAccessServers' -PropertyType MultiString `
            -Value $Server -Force | Out-Null
    }
}
