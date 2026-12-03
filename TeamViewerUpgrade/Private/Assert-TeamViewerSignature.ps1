function Assert-TeamViewerSignature {
    # Throws (and deletes the file) unless it has a valid TeamViewer signature
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [string]$Path
    )

    $signature = Get-AuthenticodeSignature -FilePath $Path
    if ($signature.Status -ne 'Valid' -or $signature.SignerCertificate.Subject -notmatch 'TeamViewer') {
        Remove-Item -Path $Path -Force -WhatIf:$false -Confirm:$false
        throw "'$(Split-Path -Path $Path -Leaf)' is not a valid TeamViewer-signed installer (signature status: $($signature.Status))."
    }
}
