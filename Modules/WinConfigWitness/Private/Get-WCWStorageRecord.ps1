function Get-WCWStorageRecord {
    $disks = @(Get-Disk -ErrorAction Stop)
    $partitions = @(Get-Partition -ErrorAction Stop)
    $volumes = @(Get-Volume -ErrorAction Stop)
    $diskIds = @{}

    foreach ($disk in $disks) {
        $id = ([string]$disk.UniqueId).Trim()
        if ([string]::IsNullOrWhiteSpace($id)) {
            throw "Disk '$($disk.Number)' has no unique ID."
        }
        if ($diskIds.ContainsKey([string]$disk.Number)) {
            throw "Multiple disks have number '$($disk.Number)'."
        }
        $diskIds[[string]$disk.Number] = $id
        New-WCWRecord -Type 'Disk' -Id $id -Properties ([ordered]@{
            FriendlyName = $disk.FriendlyName
            SerialNumber = $disk.SerialNumber
            BusType = [string]$disk.BusType
            PartitionStyle = [string]$disk.PartitionStyle
            Size = $disk.Size
            LogicalSectorSize = $disk.LogicalSectorSize
            PhysicalSectorSize = $disk.PhysicalSectorSize
            IsOffline = $disk.IsOffline
            IsReadOnly = $disk.IsReadOnly
        })
    }

    foreach ($partition in $partitions) {
        $diskNumber = [string]$partition.DiskNumber
        if (-not $diskIds.ContainsKey($diskNumber)) {
            throw "Partition references unknown disk '$diskNumber'."
        }
        $diskId = $diskIds[$diskNumber]
        $accessPaths = @($partition.AccessPaths | Where-Object { -not [string]::IsNullOrWhiteSpace($_) } | Sort-Object -Unique)
        New-WCWRecord -Type 'Partition' -Id ('{0}|{1}' -f $diskId, $partition.Offset) -Properties ([ordered]@{
            DiskId = $diskId
            Guid = [string]$partition.Guid
            Type = [string]$partition.Type
            GptType = [string]$partition.GptType
            MbrType = [string]$partition.MbrType
            Offset = $partition.Offset
            Size = $partition.Size
            DriveLetter = ([string]$partition.DriveLetter).Trim([char]0)
            AccessPaths = $accessPaths
            IsHidden = $partition.IsHidden
            IsActive = $partition.IsActive
            IsOffline = $partition.IsOffline
            IsReadOnly = $partition.IsReadOnly
        })
    }

    foreach ($volume in $volumes) {
        $id = ([string]$volume.UniqueId).Trim()
        if ([string]::IsNullOrWhiteSpace($id)) {
            throw "Volume '$($volume.DriveLetter)' has no unique ID."
        }
        New-WCWRecord -Type 'Volume' -Id $id -Properties ([ordered]@{
            DriveLetter = ([string]$volume.DriveLetter).Trim([char]0)
            FileSystemLabel = $volume.FileSystemLabel
            FileSystem = $volume.FileSystem
            AllocationUnitSize = $volume.AllocationUnitSize
            DriveType = [string]$volume.DriveType
            Size = $volume.Size
        })
    }
}
