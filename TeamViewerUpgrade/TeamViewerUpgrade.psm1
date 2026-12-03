# TeamViewerUpgrade module loader
# Dot-sources every function file, then exports only the Public functions.

# Custom download link. {ConfigId} is replaced with the -ConfigId value.
$script:DownloadUrl = 'https://customdesignservice.teamviewer.com/download/windows/v15/{ConfigId}/TeamViewer_Host_Setup_x64.exe'

$privateFiles = @(Get-ChildItem -Path (Join-Path $PSScriptRoot 'Private') -Filter '*.ps1' -Recurse)
$publicFiles  = @(Get-ChildItem -Path (Join-Path $PSScriptRoot 'Public')  -Filter '*.ps1')
$targetFiles  = @(Get-ChildItem -Path (Join-Path $PSScriptRoot 'Private\Target') -Filter '*.ps1')

foreach ($file in ($privateFiles + $publicFiles)) {
    . $file.FullName
}

# Functions in Private\Target run ON the target computer.
# Their definitions are sent to remote computers before the work starts.
$script:TargetFunctions = @($targetFiles | ForEach-Object { $_.BaseName })

Export-ModuleMember -Function ($publicFiles | ForEach-Object { $_.BaseName })
