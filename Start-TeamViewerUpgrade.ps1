<#
.SYNOPSIS
    Upgrades or removes TeamViewer on one or more computers.

.DESCRIPTION
    Entry script for the TeamViewerUpgrade module. Loads the module from the
    TeamViewerUpgrade folder next to this script and shows the results as a table.

.PARAMETER ConfigId
    Your TeamViewer custom configuration ID. Required to upgrade.

.PARAMETER InstallerPath
    Use an installer you already downloaded (.exe or .msi) instead of downloading one.
    An .msi also needs -ConfigId.

.PARAMETER AssignmentId
    Your TeamViewer assignment ID. With the MSI installer, assigns the device to
    your company silently, without the "Company assignment" prompt.

.PARAMETER Remove
    Remove TeamViewer completely instead of upgrading it.

.PARAMETER ComputerName
    One or more computers, separated by commas. Defaults to this computer.

.PARAMETER Credential
    Admin account to use on remote computers.

.PARAMETER Force
    Reinstall even if the computer is already on the same or newer version.

.PARAMETER KeepSettings
    Keep the computer's TeamViewer ID, company assignment and options.

.EXAMPLE
    .\Start-TeamViewerUpgrade.ps1 -ConfigId 1234
    Upgrades TeamViewer on this computer.

.EXAMPLE
    .\Start-TeamViewerUpgrade.ps1 -ConfigId 1234 -ComputerName PC-01, PC-02

.EXAMPLE
    .\Start-TeamViewerUpgrade.ps1 -InstallerPath .\TeamViewer_Host_Setup_x64.exe -ComputerName PC-01, PC-02

.EXAMPLE
    .\Start-TeamViewerUpgrade.ps1 -InstallerPath .\TeamViewer_Host.msi -ConfigId 6f4sc3y -AssignmentId 0001ABC... -ComputerName PC-01
    Silent install and company assignment with no prompt on the remote computer.

.EXAMPLE
    .\Start-TeamViewerUpgrade.ps1 -Remove -ComputerName PC-01, PC-02

.EXAMPLE
    .\Start-TeamViewerUpgrade.ps1 -ConfigId 1234 -ComputerName PC-01, PC-02 -WhatIf
    Shows what would happen without changing anything.
#>
[CmdletBinding(SupportsShouldProcess, DefaultParameterSetName = 'Upgrade')]
param(
    [Parameter(Mandatory, ParameterSetName = 'Upgrade')]
    [Parameter(ParameterSetName = 'UpgradeFromFile')]
    [ValidateNotNullOrEmpty()]
    [string]$ConfigId,

    [Parameter(Mandatory, ParameterSetName = 'UpgradeFromFile')]
    [ValidateScript({ Test-Path -Path $_ -PathType Leaf })]
    [string]$InstallerPath,

    [Parameter(ParameterSetName = 'Upgrade')]
    [Parameter(ParameterSetName = 'UpgradeFromFile')]
    [ValidateNotNullOrEmpty()]
    [string]$AssignmentId,

    [Parameter(Mandatory, ParameterSetName = 'Remove')]
    [switch]$Remove,

    [ValidateNotNullOrEmpty()]
    [string[]]$ComputerName = $env:COMPUTERNAME,

    [System.Management.Automation.PSCredential]$Credential,

    [Parameter(ParameterSetName = 'Upgrade')]
    [Parameter(ParameterSetName = 'UpgradeFromFile')]
    [switch]$Force,

    [Parameter(ParameterSetName = 'Upgrade')]
    [Parameter(ParameterSetName = 'UpgradeFromFile')]
    [switch]$KeepSettings
)

Import-Module -Name (Join-Path $PSScriptRoot 'TeamViewerUpgrade\TeamViewerUpgrade.psd1') -Force

# Pass ComputerName through even when it was left at its default
$PSBoundParameters['ComputerName'] = $ComputerName

Start-TeamViewerUpgrade @PSBoundParameters | Format-Table -AutoSize
