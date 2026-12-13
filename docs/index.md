---
layout: default
title: Overview
---

# Windows configuration, witnessed.

WinConfigWitness is an open-source PowerShell solution for capturing and
comparing Windows Server configuration. It helps administrators understand
changes without automatically modifying the system.

**Capture. Compare. Understand.**

## What it does

- Captures selected network, service, Windows feature, hardware, storage,
  application, operating system and .NET information.
- Exports snapshots to JSON and imports them for later comparison.
- Returns structured PowerShell objects for differences and collection errors.
- Keeps collection and comparison separate from any future user interface.

Start with [installation]({{ '/installation/' | relative_url }}), then
[capture and compare]({{ '/usage/' | relative_url }}) your first snapshots.
See [coverage]({{ '/coverage/' | relative_url }}) for what is and is not
currently collected.

> This is an early version. It does not remediate changes, run continuously,
> collect remotely, or provide a user interface.
