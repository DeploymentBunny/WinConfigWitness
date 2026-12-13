---
layout: default
title: Installation
permalink: /installation/
---

# Installation

## Requirements

- Windows Server with Windows PowerShell 5.1 or PowerShell 7.x.
- Networking cmdlets and CIM providers for the selected collectors.
- The Windows Storage module for the storage collector.
- ServerManager for Windows roles and features. PowerShell 7 may need Windows
  PowerShell compatibility to load it.
- Permissions to read the selected configuration.

Individual collection failures are reported in the snapshot; see
[usage]({{ '/usage/' | relative_url }}). Test in the intended environment:
not every Server and PowerShell combination has yet been verified.

## Install

From a checkout or extracted release containing the installer and `Modules`
directory, open PowerShell in that directory:

```powershell
& '.\Install WinConfigWitness.ps1' -WhatIf
& '.\Install WinConfigWitness.ps1'
Import-Module WinConfigWitness
```

By default, both modules are installed for the current user into the standard
Windows PowerShell and PowerShell 7 module directories under Documents.

```powershell
# Install for all users; normally requires an elevated session.
& '.\Install WinConfigWitness.ps1' -Scope AllUsers

# Install to a custom module directory.
& '.\Install WinConfigWitness.ps1' -InstallPath 'C:\MyModules'
```

A custom directory must be on `$env:PSModulePath` to import modules by name.
The installer creates versioned folders, retains identical installed versions,
and refuses to overwrite a version with different contents. It does not change
execution policy, download files or install prerequisites. If an error occurs
after some modules have been installed, those installations remain.

`WinConfigWitnessUI` is an empty module prepared for future UI functions; it
does not yet provide a user interface.
