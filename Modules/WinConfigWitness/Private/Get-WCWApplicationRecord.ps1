function Get-WCWApplicationRecord {
    foreach ($application in @(Get-WCWUninstallEntry)) {
        New-WCWRecord -Type 'Application' -Id $application.Id -Properties ([ordered]@{
            Scope = $application.Scope
            RegistryView = $application.RegistryView
            DisplayName = $application.DisplayName
            DisplayVersion = $application.DisplayVersion
            Publisher = $application.Publisher
            InstallDate = $application.InstallDate
            InstallLocation = $application.InstallLocation
            SystemComponent = $application.SystemComponent
        })
    }
}
