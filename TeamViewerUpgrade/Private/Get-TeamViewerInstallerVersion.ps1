function Get-TeamViewerInstallerVersion {
    # Returns the version of an .exe or .msi installer
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    if ($Path -notlike '*.msi') {
        return (Get-Item -Path $Path).VersionInfo.ProductVersion
    }

    # An MSI has no file version, so read ProductVersion from its Property table
    $installer = $database = $view = $record = $null
    try {
        $installer = New-Object -ComObject WindowsInstaller.Installer
        $database  = $installer.GetType().InvokeMember('OpenDatabase', 'InvokeMethod', $null, $installer, @($Path, 0))
        $view      = $database.GetType().InvokeMember('OpenView', 'InvokeMethod', $null, $database,
                        @("SELECT Value FROM Property WHERE Property = 'ProductVersion'"))
        $view.GetType().InvokeMember('Execute', 'InvokeMethod', $null, $view, $null) | Out-Null
        $record    = $view.GetType().InvokeMember('Fetch', 'InvokeMethod', $null, $view, $null)
        $version   = $record.GetType().InvokeMember('StringData', 'GetProperty', $null, $record, 1)
        $view.GetType().InvokeMember('Close', 'InvokeMethod', $null, $view, $null) | Out-Null
        $version
    }
    finally {
        # Release the MSI so it can be copied and installed afterwards
        foreach ($comObject in @($record, $view, $database, $installer)) {
            if ($comObject) { [void][Runtime.InteropServices.Marshal]::ReleaseComObject($comObject) }
        }
        [GC]::Collect()
        [GC]::WaitForPendingFinalizers()
    }
}
