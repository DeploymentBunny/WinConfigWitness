BeforeAll {
    Import-Module (Join-Path $PSScriptRoot '..\Modules\WinConfigWitness\WinConfigWitness.psd1') -Force

    function New-TestSnapshot {
        param(
            [object[]] $Records = @(),
            [string] $Name = 'Services',
            [string] $Status = 'Complete',
            [string] $Failure = $null
        )
        [pscustomobject]@{
            SchemaVersion = 1
            ComputerName = 'SERVER'
            CapturedAtUtc = '2026-01-01T00:00:00.0000000Z'
            Categories = @([pscustomobject]@{
                Name = $Name
                Status = $Status
                Error = $Failure
                Records = @($Records)
            })
        }
    }

    function New-TestRecord {
        param([string] $Id, [object] $Properties)
        [pscustomobject]@{ Type = 'Service'; Id = $Id; Properties = $Properties }
    }
}

Describe 'Get-WCWSnapshot' {
    It 'captures selected categories and retains errors without partial records' {
        InModuleScope WinConfigWitness {
            Mock Get-WCWServiceRecord {
                New-WCWRecord -Type Service -Id Example -Properties @{ StartMode = 'Auto' }
                throw 'Access denied'
            }
            Mock Get-WCWHardwareRecord {
                New-WCWRecord -Type ComputerSystem -Id System -Properties @{ Model = 'Example' }
            }
            $snapshot = Get-WCWSnapshot -Category Services, Hardware
            $snapshot.Categories.Count | Should -Be 2
            $snapshot.Categories[0].Status | Should -Be 'Failed'
            $snapshot.Categories[0].Error | Should -Match 'Access denied'
            $snapshot.Categories[0].Records.Count | Should -Be 0
            $snapshot.Categories[1].Status | Should -Be 'Complete'
            $snapshot.Categories[1].Records.Count | Should -Be 1
        }
    }

    It 'reports duplicate record identities as a collection failure' {
        InModuleScope WinConfigWitness {
            Mock Get-WCWServiceRecord {
                New-WCWRecord -Type Service -Id Example -Properties @{ StartMode = 'Auto' }
                New-WCWRecord -Type Service -Id Example -Properties @{ StartMode = 'Manual' }
            }
            $snapshot = Get-WCWSnapshot -Category Services
            $snapshot.Categories[0].Status | Should -Be 'Failed'
            $snapshot.Categories[0].Error | Should -Match 'Duplicate record'
        }
    }
}

Describe 'Network collection' {
    BeforeEach {
        Mock Get-NetAdapter -ModuleName WinConfigWitness {
            [pscustomobject]@{ InterfaceGuid = 'guid'; InterfaceIndex = 12; Name = 'Ethernet'; InterfaceDescription = 'Adapter'; MacAddress = '00-00-00-00-00-01' }
        }
        Mock Get-NetIPInterface -ModuleName WinConfigWitness {
            [pscustomobject]@{ InterfaceIndex = 12; AddressFamily = 'IPv4'; Dhcp = 'Disabled'; AutomaticMetric = 'Disabled'; InterfaceMetric = 10; NlMtu = 1500 }
        }
        Mock Get-NetIPAddress -ModuleName WinConfigWitness {
            [pscustomobject]@{ InterfaceIndex = 12; AddressFamily = 'IPv4'; IPAddress = '192.0.2.2'; PrefixLength = 24; PrefixOrigin = 'Manual'; SuffixOrigin = 'Manual' }
            [pscustomobject]@{ InterfaceIndex = 12; AddressFamily = 'IPv4'; IPAddress = '192.0.2.1'; PrefixLength = 24; PrefixOrigin = 'Manual'; SuffixOrigin = 'Manual' }
        }
        Mock Get-DnsClientServerAddress -ModuleName WinConfigWitness {
            [pscustomobject]@{ InterfaceIndex = 12; AddressFamily = [uint16]2; ServerAddresses = @('192.0.2.53', '192.0.2.54') }
            [pscustomobject]@{ InterfaceIndex = 12; AddressFamily = [uint16]23; ServerAddresses = @('2001:db8::53') }
        }
        Mock Get-NetRoute -ModuleName WinConfigWitness {
            [pscustomobject]@{ InterfaceIndex = 12; AddressFamily = 'IPv4'; DestinationPrefix = '0.0.0.0/0'; NextHop = '192.0.2.254'; RouteMetric = 5 }
            [pscustomobject]@{ InterfaceIndex = 12; AddressFamily = 'IPv4'; DestinationPrefix = '192.0.2.0/24'; NextHop = '0.0.0.0'; RouteMetric = 1 }
        }
    }

    It 'captures addresses, ordered DNS servers and default routes' {
        $snapshot = Get-WCWSnapshot -Category Network
        $snapshot.Categories[0].Status | Should -Be 'Complete'
        $interface = @($snapshot.Categories[0].Records | Where-Object Type -eq IPInterface)[0]
        $interface.Properties.IPAddresses[0] | Should -Match '^192\.0\.2\.1/'
        $interface.Properties.DnsServers[0] | Should -Be '192.0.2.53'
        $interface.Properties.DefaultRoutes.Count | Should -Be 1
        $interface.Properties.DefaultRoutes[0] | Should -Be '192.0.2.254 (metric 5)'
    }

    It 'marks the category failed when an interface DNS configuration is missing' {
        Mock Get-DnsClientServerAddress -ModuleName WinConfigWitness {}
        $snapshot = Get-WCWSnapshot -Category Network
        $snapshot.Categories[0].Status | Should -Be 'Failed'
        $snapshot.Categories[0].Error | Should -Match 'DNS configuration'
        $snapshot.Categories[0].Records.Count | Should -Be 0
    }
}

Describe 'Compare-WCWSnapshot' {
    BeforeEach {
        $before = New-TestSnapshot -Records @(
            (New-TestRecord -Id 'one' -Properties ([pscustomobject]@{ StartMode = 'Auto'; Servers = @('first', 'second'); Removed = 'value' })),
            (New-TestRecord -Id 'old' -Properties ([pscustomobject]@{ StartMode = 'Manual' }))
        )
        $after = New-TestSnapshot -Records @(
            (New-TestRecord -Id 'one' -Properties ([pscustomobject]@{ StartMode = 'Manual'; Servers = @('second', 'first'); Added = 'value' })),
            (New-TestRecord -Id 'new' -Properties ([pscustomobject]@{ StartMode = 'Auto' }))
        )
    }

    It 'reports changes to records, properties, and ordered arrays' {
        $results = @(Compare-WCWSnapshot -Reference $before -Difference $after)
        $results.Count | Should -Be 6
        @($results | Where-Object { $_.Id -eq 'new' -and $_.ChangeType -eq 'Added' }).Count | Should -Be 1
        @($results | Where-Object { $_.Id -eq 'old' -and $_.ChangeType -eq 'Removed' }).Count | Should -Be 1
        @($results | Where-Object { $_.Property -eq 'StartMode' -and $_.ReferenceValue -eq 'Auto' -and $_.DifferenceValue -eq 'Manual' }).Count | Should -Be 1
        @($results | Where-Object { $_.Property -eq 'Servers' -and $_.ChangeType -eq 'Changed' }).Count | Should -Be 1
        @($results | Where-Object { $_.Property -eq 'Added' -and $_.ChangeType -eq 'PropertyAdded' }).Count | Should -Be 1
        @($results | Where-Object { $_.Property -eq 'Removed' -and $_.ChangeType -eq 'PropertyRemoved' }).Count | Should -Be 1
    }

    It 'reports no differences for identical complete categories' {
        @(Compare-WCWSnapshot -Reference $before -Difference $before).Count | Should -Be 0
    }

    It 'reports failed or missing categories as unavailable, not removed records' {
        $failed = New-TestSnapshot -Status Failed -Failure 'Access denied'
        $result = @(Compare-WCWSnapshot -Reference $before -Difference $failed)
        $result.Count | Should -Be 1
        $result[0].ChangeType | Should -Be 'Unavailable'
        $result[0].DifferenceValue | Should -Match 'Access denied'

        $other = New-TestSnapshot -Name Hardware
        $result = @(Compare-WCWSnapshot -Reference $before -Difference $other)
        $result.Count | Should -Be 2
        @($result | Where-Object ChangeType -eq 'Unavailable').Count | Should -Be 2
    }

    It 'rejects malformed or unsupported snapshots' {
        $invalid = New-TestSnapshot
        $invalid.SchemaVersion = 2
        { Compare-WCWSnapshot -Reference $before -Difference $invalid } | Should -Throw '*unsupported*'
        $invalid = New-TestSnapshot
        $invalid.Categories = @()
        { Compare-WCWSnapshot -Reference $before -Difference $invalid } | Should -Throw '*Invalid*'
        $invalid = New-TestSnapshot -Status Failed
        { Compare-WCWSnapshot -Reference $before -Difference $invalid } | Should -Throw '*Invalid*'
    }
}

Describe 'Snapshot persistence' {
    It 'round-trips empty and ordered arrays without introducing differences' {
        $snapshot = New-TestSnapshot -Records @(
            (New-TestRecord -Id 'one' -Properties ([pscustomobject]@{ Empty = @(); Servers = @('first', 'second') }))
        )
        $path = Join-Path $TestDrive 'snapshot.json'
        Export-WCWSnapshot -Snapshot $snapshot -Path $path
        $imported = Import-WCWSnapshot -Path $path
        $imported.Categories[0].Records[0].Properties.Empty.Count | Should -Be 0
        $imported.Categories[0].Records[0].Properties.Servers[0] | Should -Be 'first'
        @(Compare-WCWSnapshot -Reference $snapshot -Difference $imported).Count | Should -Be 0
    }

    It 'rejects invalid snapshot files' {
        $path = Join-Path $TestDrive 'invalid.json'
        Set-Content -LiteralPath $path -Value '{"SchemaVersion":1,"Categories":[]}'
        { Import-WCWSnapshot -Path $path } | Should -Throw '*Invalid*'
    }
}
