function Get-WCWWindowsFeatureRecord {
    if (-not (Get-Module ServerManager)) {
        if ($PSVersionTable.PSEdition -eq 'Core') {
            Import-Module ServerManager -UseWindowsPowerShell -ErrorAction Stop
        }
        else {
            Import-Module ServerManager -ErrorAction Stop
        }
    }
    foreach ($feature in @(Get-WindowsFeature -ErrorAction Stop)) {
        New-WCWRecord -Type 'WindowsFeature' -Id $feature.Name -Properties ([ordered]@{
            InstallState = [string]$feature.InstallState
        })
    }
}
