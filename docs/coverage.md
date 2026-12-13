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

DHCP-assigned or automatically generated network values can change without an
administrator changing settings. Running service state is not captured.
Virtual machines and some hardware may report incomplete or variable values.

This is not a complete server inventory. Storage configuration, drivers,
Hyper-V, remote collection, continuous monitoring and remediation are not
implemented. Collection is read-only with respect to the system configuration.
Exporting a snapshot writes the selected JSON file.
