Set-StrictMode -Version 2.0

$functionFiles = @(
    'Private\New-WCWRecord.ps1'
    'Private\Assert-WCWSnapshot.ps1'
    'Private\Get-WCWNetworkRecord.ps1'
    'Private\Get-WCWServiceRecord.ps1'
    'Private\Get-WCWWindowsFeatureRecord.ps1'
    'Private\Get-WCWHardwareRecord.ps1'
    'Public\Get-WCWSnapshot.ps1'
    'Public\Export-WCWSnapshot.ps1'
    'Public\Import-WCWSnapshot.ps1'
    'Public\Compare-WCWSnapshot.ps1'
)
foreach ($file in $functionFiles) {
    . (Join-Path $PSScriptRoot $file)
}

Export-ModuleMember -Function Get-WCWSnapshot, Export-WCWSnapshot, Import-WCWSnapshot, Compare-WCWSnapshot
