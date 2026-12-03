@{
    RootModule        = 'TeamViewerUpgrade.psm1'
    ModuleVersion     = '2.0.0'
    GUID              = '956c2ee0-5c0d-4096-9b53-16f07a71dc0b'
    Author            = 'Shawn Nichol'
    Description       = 'Upgrades or removes TeamViewer on local and remote Windows computers. Fully removes the old version, cleans up leftovers, and silently installs a custom TeamViewer build.'
    PowerShellVersion = '5.1'
    FunctionsToExport = @('Start-TeamViewerUpgrade')
    CmdletsToExport   = @()
    VariablesToExport = @()
    AliasesToExport   = @()
}
