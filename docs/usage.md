---
layout: default
title: Usage
permalink: /usage/
---

# Capture and compare

```powershell
Import-Module WinConfigWitness

$baseline = Get-WCWSnapshot
$baseline.Categories | Select-Object Name, Status, Error
Export-WCWSnapshot -Snapshot $baseline -Path .\baseline.json

$reference = Import-WCWSnapshot -Path .\baseline.json
$current = Get-WCWSnapshot
$changes = @(Compare-WCWSnapshot -Reference $reference -Difference $current)
$changes | Format-Table Category, Type, Id, Property, ChangeType, ReferenceValue, DifferenceValue
```

To inspect the OS build and most recent boot:

```powershell
$os = Get-WCWSnapshot -Category OperatingSystem
$os.Categories | Select-Object Name, Status, Error
$os.Categories.Records | Where-Object Type -eq OperatingSystem |
    Select-Object -ExpandProperty Properties
```

To inspect registered applications and .NET versions:

```powershell
$software = Get-WCWSnapshot -Category Applications, DotNet
$software.Categories | Select-Object Name, Status, Error
($software.Categories | Where-Object Name -eq Applications).Records |
    Select-Object -ExpandProperty Properties |
    Format-Table DisplayName, DisplayVersion, Publisher, Scope
($software.Categories | Where-Object Name -eq DotNet).Records |
    Select-Object Type, Id, Properties
```

All eight categories are captured by default. Select a subset with `-Category`
when appropriate. Compare the same categories on both sides to verify them.
An older snapshot without a newly added category reports that category as
`Unavailable` when compared with a new default snapshot.

## Interpret results

| ChangeType | Meaning |
| --- | --- |
| `Changed` | An existing property has a different value. |
| `Added` / `Removed` | A record exists on only one side. |
| `PropertyAdded` / `PropertyRemoved` | A property exists on only one side of a record. |
| `Unavailable` | The category was missing or collection failed on at least one side; it could not be verified. |

Always inspect `Unavailable` results and the snapshot category errors. No
results means no differences **among successfully compared categories**, not
proof that every possible server setting was captured.

## Protect snapshots

Snapshots can contain IP addresses, service account names, executable paths and
hardware serial numbers. Store and transfer them appropriately and only
compare snapshots from trusted sources. Schema version 1 is supported;
unsupported versions are rejected.
