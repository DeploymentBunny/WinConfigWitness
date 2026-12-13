function Get-WCWOperatingSystemRecord {
    $systems = @(Get-CimInstance -ClassName Win32_OperatingSystem -ErrorAction Stop)
    if ($systems.Count -ne 1) {
        throw "Expected one Win32_OperatingSystem instance; found $($systems.Count)."
    }
    $system = $systems[0]
    if ($system.LastBootUpTime -isnot [datetime]) {
        throw 'The operating system did not report a valid last boot time.'
    }
    $version = Get-WCWWindowsVersionInfo
    $fullBuild = if ($null -ne $version.UpdateBuildRevision) {
        '{0}.{1}' -f $system.BuildNumber, $version.UpdateBuildRevision
    }
    else {
        $null
    }
    New-WCWRecord -Type 'OperatingSystem' -Id 'System' -Properties ([ordered]@{
        Caption = $system.Caption
        Version = $system.Version
        BuildNumber = $system.BuildNumber
        UpdateBuildRevision = $version.UpdateBuildRevision
        FullBuild = $fullBuild
        EditionId = $version.EditionId
        DisplayVersion = $version.DisplayVersion
        ReleaseId = $version.ReleaseId
        Architecture = $system.OSArchitecture
        LastBootUpTimeUtc = $system.LastBootUpTime.ToUniversalTime().ToString('o')
    })

    foreach ($hotfix in @(Get-CimInstance -ClassName Win32_QuickFixEngineering -ErrorAction Stop)) {
        $installedOn = if ($hotfix.InstalledOn -is [datetime]) {
            $hotfix.InstalledOn.ToString('yyyy-MM-dd', [System.Globalization.CultureInfo]::InvariantCulture)
        }
        else {
            $hotfix.InstalledOn
        }
        New-WCWRecord -Type 'Hotfix' -Id $hotfix.HotFixID -Properties ([ordered]@{
            Description = $hotfix.Description
            InstalledOn = $installedOn
        })
    }
}
