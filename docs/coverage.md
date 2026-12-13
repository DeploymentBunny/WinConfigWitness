---
layout: default
title: Coverage
permalink: /coverage/
---

# Coverage and limitations

| Category | Currently captured |
| --- | --- |
| `Network` | Visible adapters, IP interface settings, addresses, DNS server order and default routes. |
| `Services` | Identity, startup mode, account, executable path and service type. |
| `WindowsFeatures` | Role and feature installation states. |
| `Hardware` | Computer model and memory total, processors and physical memory modules reported by CIM. |
| `Storage` | Disks, partitions, access paths and volumes from the Windows Storage module. |
| `Applications` | Named machine uninstall-registry entries and current-user uninstall-registry entries. |
| `OperatingSystem` | OS version and build, update build revision, last boot time, and CIM quick-fix entries. |
| `DotNet` | .NET Framework registry versions and shared runtime directories in standard Program Files locations. |

DHCP-assigned or automatically generated network values can change without an
administrator changing settings. Running service state is not captured.
Virtual machines and some hardware may report incomplete or variable values.
Storage free space and operational health are not captured. Disks and volumes
without a unique ID cause storage collection to fail rather than producing an
unreliable comparison.

Applications are limited to uninstall registry entries: portable software,
MSIX packages and other users' applications are not comprehensively captured.
Use the same collection account to compare current-user entries. OS boot time
is an observation and changes after a restart. `Win32_QuickFixEngineering`
does not list every Windows update, and the snapshot cannot determine whether
the system is fully patched without an authoritative reference. .NET runtime
directories outside the standard Program Files locations are not included.

This is not a complete server inventory. Storage pools, drivers,
Hyper-V, remote collection, continuous monitoring and remediation are not
implemented. Collection is read-only with respect to the system configuration.
Exporting a snapshot writes the selected JSON file.
