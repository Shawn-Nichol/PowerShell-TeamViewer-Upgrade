function Invoke-TeamViewerOnComputer {
    # Runs the upgrade or removal on one computer: directly on this computer,
    # or through a PowerShell Remoting session on a remote one.
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$ComputerName,

        [Parameter(Mandatory)]
        [hashtable]$TargetParams,

        [string]$InstallerPath,

        [System.Management.Automation.PSCredential]$Credential
    )

    $params  = $TargetParams.Clone()   # don't change the caller's copy
    $isLocal = $ComputerName -in @($env:COMPUTERNAME, 'localhost', '.')

    try {
        if ($isLocal) {
            return Invoke-TeamViewerTarget @params
        }

        if (-not (Test-Connection -ComputerName $ComputerName -Count 1 -Quiet)) {
            return New-TeamViewerResult -ComputerName $ComputerName -Status 'Offline'
        }

        $sessionParams = @{ ComputerName = $ComputerName; ErrorAction = 'Stop' }
        if ($Credential) { $sessionParams.Credential = $Credential }
        $session      = New-PSSession @sessionParams
        $remoteFolder = $null

        try {
            Import-TeamViewerTargetFunction -Session $session

            # Copy the installer into a new, uniquely named folder on the target
            if ($InstallerPath -and -not $params.Preview) {
                $remoteFolder = Invoke-Command -Session $session -ScriptBlock {
                    $path = Join-Path $env:SystemRoot ('Temp\TeamViewerUpgrade_{0}' -f [guid]::NewGuid().ToString('N'))
                    New-Item -Path $path -ItemType Directory -Force | Out-Null
                    $path
                }
                $remoteInstaller = Join-Path $remoteFolder (Split-Path -Path $InstallerPath -Leaf)
                Copy-Item -Path $InstallerPath -Destination $remoteInstaller -ToSession $session -Force -WhatIf:$false -Confirm:$false
                $params.InstallerFile = $remoteInstaller
            }

            Invoke-Command -Session $session -ScriptBlock {
                param($Arguments)
                Invoke-TeamViewerTarget @Arguments
            } -ArgumentList $params |
                Select-Object ComputerName, Status, PreviousVersion, NewVersion, Notes
        }
        finally {
            if ($remoteFolder) {
                Invoke-Command -Session $session -ScriptBlock {
                    param($Folder)
                    Remove-Item -Path $Folder -Recurse -Force -ErrorAction SilentlyContinue
                } -ArgumentList $remoteFolder
            }
            Remove-PSSession -Session $session -WhatIf:$false -Confirm:$false
        }
    }
    catch {
        New-TeamViewerResult -ComputerName $ComputerName -Status 'Error' -Notes $_.Exception.Message
    }
}
