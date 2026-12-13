function Assert-WCWSnapshot {
    param([object] $Snapshot)

    if ($null -eq $Snapshot -or $null -eq $Snapshot.PSObject.Properties['SchemaVersion'] -or
        $Snapshot.SchemaVersion -ne 1 -or $null -eq $Snapshot.PSObject.Properties['Categories'] -or
        $Snapshot.Categories -isnot [array] -or $Snapshot.Categories.Count -eq 0) {
        throw 'Invalid or unsupported WinConfigWitness snapshot. Expected schema version 1 and categories.'
    }
    $categoryNames = @{}
    foreach ($category in $Snapshot.Categories) {
        if ($null -eq $category -or $null -eq $category.PSObject.Properties['Name'] -or
            [string]::IsNullOrWhiteSpace([string]$category.Name) -or
            $null -eq $category.PSObject.Properties['Status'] -or
            $category.Status -notin @('Complete', 'Failed') -or
            $null -eq $category.PSObject.Properties['Error'] -or
            ($category.Status -eq 'Failed' -and [string]::IsNullOrWhiteSpace([string]$category.Error)) -or
            $null -eq $category.PSObject.Properties['Records'] -or $category.Records -isnot [array] -or
            ($category.Status -eq 'Failed' -and $category.Records.Count -ne 0)) {
            throw 'Invalid snapshot category.'
        }
        if ($categoryNames.ContainsKey([string]$category.Name)) {
            throw "Duplicate snapshot category '$($category.Name)'."
        }
        $categoryNames[[string]$category.Name] = $true
        $recordIds = @{}
        foreach ($record in $category.Records) {
            if ($null -eq $record -or $null -eq $record.PSObject.Properties['Type'] -or
                $null -eq $record.PSObject.Properties['Id'] -or
                [string]::IsNullOrWhiteSpace([string]$record.Type) -or
                [string]::IsNullOrWhiteSpace([string]$record.Id) -or
                $null -eq $record.PSObject.Properties['Properties'] -or $record.Properties -isnot [pscustomobject]) {
                throw "Invalid record in snapshot category '$($category.Name)'."
            }
            $key = '{0}|{1}' -f $record.Type, $record.Id
            if ($recordIds.ContainsKey($key)) {
                throw "Duplicate record '$key' in snapshot category '$($category.Name)'."
            }
            $recordIds[$key] = $true
        }
    }
}
