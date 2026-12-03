function New-TeamViewerResult {
    # Builds one row of the results table for computers that could not be reached
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$ComputerName,

        [Parameter(Mandatory)]
        [string]$Status,

        [string]$Notes = ''
    )

    [PSCustomObject]@{
        ComputerName    = $ComputerName
        Status          = $Status
        PreviousVersion = ''
        NewVersion      = ''
        Notes           = $Notes
    }
}
