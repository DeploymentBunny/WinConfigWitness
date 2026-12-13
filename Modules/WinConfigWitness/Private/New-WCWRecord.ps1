function New-WCWRecord {
    param(
        [string] $Type,
        [string] $Id,
        [System.Collections.IDictionary] $Properties
    )

    [pscustomobject]@{
        Type = $Type
        Id = $Id
        Properties = [pscustomobject]$Properties
    }
}
