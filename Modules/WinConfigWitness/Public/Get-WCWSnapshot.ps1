function Get-WCWSnapshot {
    [CmdletBinding()]
    param(
        [ValidateNotNullOrEmpty()]
        [ValidateSet('Network', 'Services', 'WindowsFeatures', 'Hardware', 'Storage', 'Applications', 'OperatingSystem', 'DotNet')]
        [string[]] $Category = @('Network', 'Services', 'WindowsFeatures', 'Hardware', 'Storage', 'Applications', 'OperatingSystem', 'DotNet')
    )

    $categories = foreach ($name in @($Category | Select-Object -Unique)) {
        try {
            $records = @(switch ($name) {
                'Network' { Get-WCWNetworkRecord }
                'Services' { Get-WCWServiceRecord }
                'WindowsFeatures' { Get-WCWWindowsFeatureRecord }
                'Hardware' { Get-WCWHardwareRecord }
                'Storage' { Get-WCWStorageRecord }
                'Applications' { Get-WCWApplicationRecord }
                'OperatingSystem' { Get-WCWOperatingSystemRecord }
                'DotNet' {
                    Get-WCWDotNetFrameworkRecord
                    Get-WCWDotNetRuntimeRecord
                }
            })
            $result = [pscustomobject]@{ Name = $name; Status = 'Complete'; Error = $null; Records = $records }
            Assert-WCWSnapshot ([pscustomobject]@{ SchemaVersion = 1; Categories = @($result) })
            $result
        }
        catch {
            [pscustomobject]@{ Name = $name; Status = 'Failed'; Error = $_.Exception.Message; Records = @() }
        }
    }
    [pscustomobject]@{
        SchemaVersion = 1
        ComputerName = $env:COMPUTERNAME
        CapturedAtUtc = [datetime]::UtcNow.ToString('o')
        Categories = @($categories)
    }
}
