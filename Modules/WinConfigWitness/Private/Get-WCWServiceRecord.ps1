function Get-WCWServiceRecord {
    foreach ($service in @(Get-CimInstance -ClassName Win32_Service -ErrorAction Stop)) {
        New-WCWRecord -Type 'Service' -Id $service.Name -Properties ([ordered]@{
            DisplayName = $service.DisplayName
            StartMode = $service.StartMode
            StartName = $service.StartName
            PathName = $service.PathName
            ServiceType = $service.ServiceType
        })
    }
}
