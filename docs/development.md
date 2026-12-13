---
layout: default
title: Development
permalink: /development/
---

# Development

The `Modules/WinConfigWitness` module provides collection, persistence and
comparison. `Modules/WinConfigWitnessUI` is a separate placeholder for future
UI functions; the core module does not depend on it.

UI functions belong in individual `.ps1` files in `Public` or `Private`.
Public filenames must match their function names, which must also be listed in
the UI manifest's `FunctionsToExport`. Private functions load first and are
not exported.

With Pester 5 installed, run the tests from the repository root:

```powershell
Invoke-Pester .\tests
```

Collector tests use mocks. Test real collection separately on the Windows
Server and PowerShell versions used in the target environment.

## Publishing this documentation

After committing and pushing `docs` to the chosen branch, open the repository's
**Settings > Pages** and select **Deploy from a branch**, that branch, and
`/docs`. The site is prepared for the project URL
`https://deploymentbunny.github.io/WinConfigWitness/`. GitHub Pages must be
enabled in the repository settings; adding these files does not publish it.

If publishing under a different repository path, update `baseurl` in
`docs/_config.yml`. Internal navigation uses Jekyll's `relative_url` filter.
