---
layout: default
title: Usage
permalink: /usage/
---

# Capture and compare

```powershell
Import-Module WinConfigWitness

$baseline = Get-WCWSnapshot -Category Network, Services, WindowsFeatures, Hardware
$baseline.Categories | Select-Object Name, Status, Error
Export-WCWSnapshot -Snapshot $baseline -Path .\baseline.json

$reference = Import-WCWSnapshot -Path .\baseline.json
$current = Get-WCWSnapshot -Category Network, Services, WindowsFeatures, Hardware
$changes = @(Compare-WCWSnapshot -Reference $reference -Difference $current)
$changes | Format-Table Category, Type, Id, Property, ChangeType, ReferenceValue, DifferenceValue
```

All four categories are captured by default. Select a subset with `-Category`
when appropriate. Compare the same categories on both sides to verify them.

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
