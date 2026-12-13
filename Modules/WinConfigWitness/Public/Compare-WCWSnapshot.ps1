function Compare-WCWSnapshot {
    [CmdletBinding()]
    param(
        [Parameter(Mandatory)]
        [object] $Reference,
        [Parameter(Mandatory)]
        [object] $Difference
    )
    Assert-WCWSnapshot $Reference
    Assert-WCWSnapshot $Difference
    $referenceCategories = @{}
    $differenceCategories = @{}
    foreach ($category in $Reference.Categories) { $referenceCategories[$category.Name] = $category }
    foreach ($category in $Difference.Categories) { $differenceCategories[$category.Name] = $category }

    foreach ($name in @(@($referenceCategories.Keys) + @($differenceCategories.Keys) | Sort-Object -Unique)) {
        $old = $referenceCategories[$name]
        $new = $differenceCategories[$name]
        if ($null -eq $old -or $null -eq $new -or $old.Status -ne 'Complete' -or $new.Status -ne 'Complete') {
            $oldStatus = if ($null -eq $old) { 'Not captured' } elseif ($old.Status -eq 'Failed') { "Failed: $($old.Error)" } else { $old.Status }
            $newStatus = if ($null -eq $new) { 'Not captured' } elseif ($new.Status -eq 'Failed') { "Failed: $($new.Error)" } else { $new.Status }
            [pscustomobject]@{ Category = $name; Type = $null; Id = $null; Property = $null; ChangeType = 'Unavailable'; ReferenceValue = $oldStatus; DifferenceValue = $newStatus }
            continue
        }
        $oldRecords = @{}
        $newRecords = @{}
        foreach ($record in $old.Records) { $oldRecords[('{0}|{1}' -f $record.Type, $record.Id)] = $record }
        foreach ($record in $new.Records) { $newRecords[('{0}|{1}' -f $record.Type, $record.Id)] = $record }
        foreach ($key in @(@($oldRecords.Keys) + @($newRecords.Keys) | Sort-Object -Unique)) {
            $before = $oldRecords[$key]
            $after = $newRecords[$key]
            if ($null -eq $before -or $null -eq $after) {
                $item = if ($null -eq $before) { $after } else { $before }
                $change = if ($null -eq $before) { 'Added' } else { 'Removed' }
                [pscustomobject]@{ Category = $name; Type = $item.Type; Id = $item.Id; Property = $null; ChangeType = $change; ReferenceValue = $before; DifferenceValue = $after }
                continue
            }
            $oldProperties = @{}
            $newProperties = @{}
            foreach ($property in $before.Properties.PSObject.Properties) { $oldProperties[$property.Name] = $property.Value }
            foreach ($property in $after.Properties.PSObject.Properties) { $newProperties[$property.Name] = $property.Value }
            foreach ($propertyName in @(@($oldProperties.Keys) + @($newProperties.Keys) | Sort-Object -Unique)) {
                $oldValue = $oldProperties[$propertyName]
                $newValue = $newProperties[$propertyName]
                if (-not $oldProperties.ContainsKey($propertyName) -or -not $newProperties.ContainsKey($propertyName) -or
                    (ConvertTo-Json -InputObject $oldValue -Compress -Depth 20) -cne (ConvertTo-Json -InputObject $newValue -Compress -Depth 20)) {
                    $change = if (-not $oldProperties.ContainsKey($propertyName)) { 'PropertyAdded' } elseif (-not $newProperties.ContainsKey($propertyName)) { 'PropertyRemoved' } else { 'Changed' }
                    [pscustomobject]@{ Category = $name; Type = $after.Type; Id = $after.Id; Property = $propertyName; ChangeType = $change; ReferenceValue = $oldValue; DifferenceValue = $newValue }
                }
            }
        }
    }
}
