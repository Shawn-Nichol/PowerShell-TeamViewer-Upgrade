function Import-TeamViewerTargetFunction {
    # Copies the functions in Private\Target into a remote session, so the
    # remote computer can run them without having this module installed.
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [System.Management.Automation.Runspaces.PSSession]$Session
    )

    $definitions = foreach ($name in $script:TargetFunctions) {
        $body = (Get-Command -Name $name -CommandType Function).Definition
        "function $name {`n$body`n}"
    }

    $code = $definitions -join "`n`n"
    Invoke-Command -Session $Session -ScriptBlock ([scriptblock]::Create($code))
}
