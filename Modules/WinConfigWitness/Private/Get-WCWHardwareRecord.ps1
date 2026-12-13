function Get-WCWHardwareRecord {
    $systems = @(Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction Stop)
    if ($systems.Count -ne 1) {
        throw "Expected one Win32_ComputerSystem instance; found $($systems.Count)."
    }
    New-WCWRecord -Type 'ComputerSystem' -Id 'System' -Properties ([ordered]@{
        Manufacturer = $systems[0].Manufacturer
        Model = $systems[0].Model
        TotalPhysicalMemory = $systems[0].TotalPhysicalMemory
        NumberOfLogicalProcessors = $systems[0].NumberOfLogicalProcessors
    })

    foreach ($processor in @(Get-CimInstance -ClassName Win32_Processor -ErrorAction Stop)) {
        New-WCWRecord -Type 'Processor' -Id $processor.DeviceID -Properties ([ordered]@{
            Name = $processor.Name
            Manufacturer = $processor.Manufacturer
            NumberOfCores = $processor.NumberOfCores
            NumberOfLogicalProcessors = $processor.NumberOfLogicalProcessors
            MaxClockSpeed = $processor.MaxClockSpeed
        })
    }
    foreach ($memory in @(Get-CimInstance -ClassName Win32_PhysicalMemory -ErrorAction Stop)) {
        New-WCWRecord -Type 'PhysicalMemory' -Id $memory.Tag -Properties ([ordered]@{
            DeviceLocator = $memory.DeviceLocator
            BankLabel = $memory.BankLabel
            Capacity = $memory.Capacity
            Speed = $memory.Speed
            Manufacturer = $memory.Manufacturer
            PartNumber = $memory.PartNumber
            SerialNumber = $memory.SerialNumber
        })
    }
}
