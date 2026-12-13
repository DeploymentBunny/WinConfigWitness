@{
    RootModule = 'WinConfigWitness.psm1'
    ModuleVersion = '0.1.1'
    GUID = 'f7ff6cf5-7613-4f3d-af76-d20e2869c5e0'
    Author = 'WinConfigWitness contributors'
    Description = 'Capture and compare Windows Server configuration without modifying it.'
    PowerShellVersion = '5.1'
    FunctionsToExport = @(
        'Get-WCWSnapshot'
        'Export-WCWSnapshot'
        'Import-WCWSnapshot'
        'Compare-WCWSnapshot'
    )
    CmdletsToExport = @()
    VariablesToExport = @()
    AliasesToExport = @()
}
