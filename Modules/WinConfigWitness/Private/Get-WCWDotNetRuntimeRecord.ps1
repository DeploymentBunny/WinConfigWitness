function Get-WCWDotNetRuntimeRecord {
    foreach ($root in @(Get-WCWDotNetRuntimeRoot)) {
        $shared = Join-Path $root 'shared'
        try {
            $item = Get-Item -LiteralPath $shared -ErrorAction Stop
        }
        catch [System.Management.Automation.ItemNotFoundException] {
            continue
        }
        if (-not $item.PSIsContainer) {
            throw ".NET shared runtime path '$shared' is not a directory."
        }
        foreach ($framework in @(Get-ChildItem -LiteralPath $shared -Directory -ErrorAction Stop)) {
            foreach ($version in @(Get-ChildItem -LiteralPath $framework.FullName -Directory -ErrorAction Stop)) {
                New-WCWRecord -Type 'DotNetRuntime' -Id $version.FullName -Properties ([ordered]@{
                    Framework = $framework.Name
                    Version = $version.Name
                    InstallRoot = $root
                })
            }
        }
    }
}
