<#
.SYNOPSIS
    Upgrades out-of-date TeamViewer installs by fully removing the old version and
    installing your custom TeamViewer build.

.DESCRIPTION
    Downloads your custom TeamViewer installer once using your config ID, then for
    each computer:
      1. Compares the installed TeamViewer version to the downloaded installer
      2. Stops the TeamViewer service and processes
      3. Runs the official uninstaller
      4. Deletes the leftover Program Files folders and registry keys
      5. Silently installs the new version and confirms it installed

.PARAMETER ConfigId
    Required. Your TeamViewer custom configuration ID.

.PARAMETER ComputerName
    One or more computers to upgrade. Defaults to the local computer.

.PARAMETER ComputerList
    Path to a text file with one computer name per line.

.PARAMETER Force
    Reinstall even if the computer is already on the same or newer version.

.EXAMPLE
    .\Start-TeamViewerUpgrade.ps1 -ConfigId 1234
    Upgrades TeamViewer on this computer.

.EXAMPLE
    .\Start-TeamViewerUpgrade.ps1 -ConfigId 1234 -ComputerName PC-01, PC-02

.EXAMPLE
    .\Start-TeamViewerUpgrade.ps1 -ConfigId 1234 -ComputerList .\computers.txt

.EXAMPLE
    .\Start-TeamViewerUpgrade.ps1 -ConfigId 1234 -ComputerList .\computers.txt -WhatIf
    Shows what would happen without changing anything.
#>
[CmdletBinding(SupportsShouldProcess, DefaultParameterSetName = 'ByName')]
param(
    [Parameter(Mandatory)]
    [string]$ConfigId,

    [Parameter(ParameterSetName = 'ByName')]
    [string[]]$ComputerName = $env:COMPUTERNAME,

    [Parameter(Mandatory, ParameterSetName = 'ByList')]
    [ValidateScript({ Test-Path $_ -PathType Leaf })]
    [string]$ComputerList,

    [System.Management.Automation.PSCredential]$Credential,

    [switch]$Force
)

# Custom download link. {ConfigId} is replaced with the -ConfigId value.
$DownloadUrl = 'https://custom.teamviewer.com/{ConfigId}'

#region Functions

function Save-TeamViewerInstaller {
    param([string]$Url, [string]$Destination)

    Write-Host "Downloading TeamViewer installer..." -ForegroundColor Cyan
    [Net.ServicePointManager]::SecurityProtocol = [Net.SecurityProtocolType]::Tls12
    Invoke-WebRequest -Uri $Url -OutFile $Destination -UseBasicParsing `
        -UserAgent 'Mozilla/5.0 (Windows NT 10.0; Win64; x64)'

    # Make sure we got a real TeamViewer installer and not an error page
    $signature = Get-AuthenticodeSignature -FilePath $Destination
    if ($signature.Status -ne 'Valid' -or $signature.SignerCertificate.Subject -notmatch 'TeamViewer') {
        Remove-Item $Destination -Force -WhatIf:$false
        throw "The download is not a valid TeamViewer-signed installer. Check the config ID and download URL."
    }
}

# Everything below runs ON the target computer
$upgradeScript = {
    param($InstallerFile, $NewVersion, $Force, $DoWhatIf)

    $WhatIfPreference = $DoWhatIf

    $uninstallKeys = @(
        'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall\*',
        'HKLM:\SOFTWARE\WOW6432Node\Microsoft\Windows\CurrentVersion\Uninstall\*'
    )

    function Get-TeamViewerInstall {
        Get-ItemProperty -Path $uninstallKeys -ErrorAction SilentlyContinue |
            Where-Object { $_.DisplayName -like 'TeamViewer*' }
    }

    $installed = @(Get-TeamViewerInstall)
    $oldVersion = ($installed.DisplayVersion | Select-Object -Unique) -join '; '

    $result = [ordered]@{
        ComputerName    = $env:COMPUTERNAME
        Status          = ''
        PreviousVersion = $oldVersion
        NewVersion      = ''
        Notes           = ''
    }

    # 1. Version check
    $upToDate = $installed | Where-Object {
        try { [version]$_.DisplayVersion -ge [version]$NewVersion } catch { $false }
    }
    if ($upToDate -and -not $Force) {
        $result.Status = 'Up to date'
        return [PSCustomObject]$result
    }

    if ($DoWhatIf) {
        $result.Status = 'WhatIf'
        $result.Notes  = "Would replace '$oldVersion' with $NewVersion"
        return [PSCustomObject]$result
    }

    # 2. Stop TeamViewer
    Stop-Service -Name 'TeamViewer*' -Force -ErrorAction SilentlyContinue
    Get-Process -Name 'TeamViewer*', 'tv_w32', 'tv_x64' -ErrorAction SilentlyContinue |
        Stop-Process -Force -ErrorAction SilentlyContinue
    Start-Sleep -Seconds 3

    # 3. Run the official uninstaller
    foreach ($app in $installed) {
        if ($app.WindowsInstaller -eq 1) {
            Start-Process msiexec.exe -ArgumentList "/x $($app.PSChildName) /qn /norestart" -Wait
        }
        elseif ($app.UninstallString) {
            $uninstaller = ($app.UninstallString -replace '"', '').Trim()
            if ($uninstaller -match '^(.+?\.exe)') { $uninstaller = $Matches[1] }
            if (Test-Path $uninstaller) {
                Start-Process $uninstaller -ArgumentList '/S' -Wait
            }
        }
    }
    Start-Sleep -Seconds 10   # the uninstaller can exit before it finishes cleaning up

    # 4. Remove leftovers that block the new install
    if (Get-Service -Name 'TeamViewer' -ErrorAction SilentlyContinue) {
        sc.exe delete TeamViewer | Out-Null
    }

    Get-TeamViewerInstall | ForEach-Object {
        Remove-Item -Path $_.PSPath -Recurse -Force -ErrorAction SilentlyContinue
    }

    $leftovers = @(
        'HKLM:\SOFTWARE\TeamViewer',
        'HKLM:\SOFTWARE\WOW6432Node\TeamViewer',
        "$env:ProgramFiles\TeamViewer",
        "${env:ProgramFiles(x86)}\TeamViewer"
    )
    foreach ($path in $leftovers) {
        if (Test-Path $path) {
            Remove-Item -Path $path -Recurse -Force -ErrorAction SilentlyContinue
            if (Test-Path $path) { $result.Notes += "Could not fully remove $path. " }
        }
    }

    # 5. Install the new version
    $install = Start-Process -FilePath $InstallerFile -ArgumentList '/S' -Wait -PassThru
    Start-Sleep -Seconds 5
    Remove-Item $InstallerFile -Force -ErrorAction SilentlyContinue

    $newInstall = Get-TeamViewerInstall | Select-Object -First 1
    $result.NewVersion = $newInstall.DisplayVersion

    if ($install.ExitCode -eq 0 -and $newInstall) {
        $result.Status = 'Upgraded'
    }
    else {
        $result.Status = 'Failed'
        $result.Notes += "Installer exit code $($install.ExitCode)."
    }

    [PSCustomObject]$result
}

#endregion

#region Main

if ($PSCmdlet.ParameterSetName -eq 'ByList') {
    $ComputerName = Get-Content $ComputerList |
        ForEach-Object { $_.Trim() } |
        Where-Object { $_ }
}

# Download the installer once and reuse it for every computer.
# Use the temp folder if it exists; otherwise create it (falls back to C:\Windows\Temp if TEMP isn't set).
$tempFolder = if ($env:TEMP) { $env:TEMP } else { 'C:\Windows\Temp' }
if (-not (Test-Path $tempFolder)) {
    New-Item -Path $tempFolder -ItemType Directory -Force -WhatIf:$false | Out-Null
}
$installerPath = Join-Path $tempFolder 'TeamViewer_Setup.exe'
Save-TeamViewerInstaller -Url ($DownloadUrl -replace '\{ConfigId\}', $ConfigId) -Destination $installerPath
$newVersion = (Get-Item $installerPath).VersionInfo.ProductVersion
Write-Host "Installer version: $newVersion`n" -ForegroundColor Cyan

$results = foreach ($computer in $ComputerName) {
    Write-Host "=== $computer ===" -ForegroundColor Yellow
    $isLocal = $computer -in @($env:COMPUTERNAME, 'localhost', '.')

    try {
        if ($isLocal) {
            & $upgradeScript $installerPath $newVersion $Force.IsPresent $WhatIfPreference
            continue
        }

        if (-not (Test-Connection -ComputerName $computer -Count 1 -Quiet)) {
            [PSCustomObject]@{ ComputerName = $computer; Status = 'Offline'; PreviousVersion = ''; NewVersion = ''; Notes = '' }
            continue
        }

        $sessionParams = @{ ComputerName = $computer; ErrorAction = 'Stop' }
        if ($Credential) { $sessionParams.Credential = $Credential }
        $session = New-PSSession @sessionParams

        # Copy the installer to the target computer, then run the upgrade there
        $remoteFolder    = 'C:\Windows\Temp'
        $remoteInstaller = Join-Path $remoteFolder 'TeamViewer_Setup.exe'
        Invoke-Command -Session $session -ScriptBlock {
            param($Folder)
            if (-not (Test-Path $Folder)) { New-Item -Path $Folder -ItemType Directory -Force | Out-Null }
        } -ArgumentList $remoteFolder
        Copy-Item -Path $installerPath -Destination $remoteInstaller -ToSession $session -Force -WhatIf:$false

        Invoke-Command -Session $session -ScriptBlock $upgradeScript `
            -ArgumentList $remoteInstaller, $newVersion, $Force.IsPresent, $WhatIfPreference |
            Select-Object ComputerName, Status, PreviousVersion, NewVersion, Notes

        Remove-PSSession $session -WhatIf:$false
    }
    catch {
        [PSCustomObject]@{ ComputerName = $computer; Status = 'Error'; PreviousVersion = ''; NewVersion = ''; Notes = $_.Exception.Message }
    }
}

Remove-Item $installerPath -Force -ErrorAction SilentlyContinue -WhatIf:$false
$results | Format-Table -AutoSize

#endregion
