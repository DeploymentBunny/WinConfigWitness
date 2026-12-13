# WinConfigWitness

**Windows Server Configuration Change Detection & Verification**

*Capture. Compare. Understand.*

WinConfigWitness is a PowerShell module for capturing and comparing Windows
Server configuration. It does not remediate drift or change system settings.

Documentation for GitHub Pages is maintained in [docs](docs/index.md).
Publishing instructions are in [development](docs/development.md).

## Requirements

- Windows Server with Windows PowerShell 5.1 or PowerShell 7.x.
- The networking cmdlets and CIM providers used by the selected collectors.
- The Windows Storage module for disks, partitions, and volumes.
- The ServerManager module for roles and features. In PowerShell 7, Windows
  PowerShell compatibility may be required to load it.
- Sufficient permissions to read the selected configuration. Failures are
  recorded in the snapshot instead of being treated as an empty configuration.

## Installation

From a checkout or extracted release containing this script and the `Modules`
directory, run:

```powershell
& '.\Install WinConfigWitness.ps1'
```

By default, the installer installs both modules for the current user into the
standard Windows PowerShell and PowerShell 7 module directories under Documents.
Use `-Scope AllUsers` for the standard system-wide directories (normally requires
an elevated PowerShell session), or `-InstallPath <directory>` to install into
one custom module directory. A custom directory must be on `$env:PSModulePath`
to import the modules by name. Use `-WhatIf` to preview the installation.

Each module is installed into its own versioned folder. Identical existing
versions are retained; an existing version with different contents causes an
error and is never overwritten. The installer does not change execution
policy, install prerequisites, or download files. If an error occurs after
some modules have been installed, those completed installations remain in place.

## Getting started

```powershell
Import-Module WinConfigWitness

$baseline = Get-WCWSnapshot
$baseline.Categories | Select-Object Name, Status, Error
Export-WCWSnapshot -Snapshot $baseline -Path .\baseline.json

$reference = Import-WCWSnapshot -Path .\baseline.json
$current = Get-WCWSnapshot
Compare-WCWSnapshot -Reference $reference -Difference $current
```

For example, to inspect the OS build and most recent boot:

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

By default all eight categories are captured. Select categories with
`-Category` when needed. Snapshot and comparison results
are PowerShell objects that can be used by scripts or a future UI. A comparison
returns `Added`, `Removed`, `Changed`, `PropertyAdded`, `PropertyRemoved`, or
`Unavailable` results. An unavailable category was not captured successfully
on both sides and cannot be verified; inspect its status and error before
interpreting the comparison. No results means no differences **among the
successfully compared categories**.
Older snapshots without a newly added category produce an `Unavailable` result
for it when compared with a new default snapshot.

## Captured configuration and limitations

- **Network:** visible adapters, IP interface settings, addresses, DNS server
  order, and default routes. DHCP-assigned or automatically generated values
  can change without an administrator changing configuration.
- **Services:** service identity, startup mode, account, executable path, and
  type. Running state is not captured.
- **WindowsFeatures:** role and feature installation states.
- **Hardware:** computer model and memory total, processors, and physical memory
  modules as reported by CIM. Virtual machines and some hardware may report
  incomplete or variable values.
- **Storage:** disks, partitions, access paths, and volumes as reported by the
  Windows Storage module. Free space and operational health are not captured.
  Disks and volumes without a unique ID cause the category to fail rather than
  producing an unreliable comparison.
- **Applications:** named entries in the machine uninstall registry and the
  current user's uninstall registry. Portable applications, MSIX packages, and
  other users' installations are not comprehensively inventoried. Use the same
  collection account when comparing user-specific entries.
- **OperatingSystem:** OS version, build and update build revision, last boot
  time in UTC, and hotfixes reported by `Win32_QuickFixEngineering`. A restart
  is reported as a change. The hotfix list is not a complete Windows Update
  inventory and does not establish whether the machine is fully patched.
- **DotNet:** installed .NET Framework registry entries and shared .NET runtime
  directories in standard Program Files locations. Private or custom runtime
  installations are not included. The .NET Framework 4 Full profile also
  reports a version inferred from its `Release` value.

This is not a complete server inventory. Storage pools, drivers,
Hyper-V, remediation, remote collection, and continuous monitoring are not
implemented. Snapshot schema version 1 is validated on import and comparison;
unknown schema versions are rejected.

The `Modules` directory also contains `WinConfigWitnessUI`, a separate
placeholder module for future UI functions. It does not yet provide a user
interface or export any commands. Add UI functions as individual `.ps1` files
under its `Public` or `Private` directory; public filenames must match their
function names and those names must also be listed in the module manifest's
`FunctionsToExport`. Private functions are loaded first and are not exported.
The core module does not depend on it.

Snapshots can contain sensitive infrastructure details, including account
names, IP addresses, executable paths, and hardware serial numbers. Store and
transfer them accordingly. Only compare snapshots from trusted sources.

## Tests

With Pester 5 installed, run `Invoke-Pester .\tests` from the repository root.
Collector tests use mocks; validate actual collection on each supported Windows
Server and PowerShell version in the target environment as well.
