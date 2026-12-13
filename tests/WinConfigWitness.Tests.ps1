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

    It 'includes storage in the default category selection' {
        InModuleScope WinConfigWitness {
            Mock Get-WCWNetworkRecord {}
            Mock Get-WCWServiceRecord {}
            Mock Get-WCWWindowsFeatureRecord {}
            Mock Get-WCWHardwareRecord {}
            Mock Get-WCWStorageRecord {}
            Mock Get-WCWApplicationRecord {}
            Mock Get-WCWOperatingSystemRecord {}
            Mock Get-WCWDotNetFrameworkRecord {}
            Mock Get-WCWDotNetRuntimeRecord {}
            $snapshot = Get-WCWSnapshot
            @($snapshot.Categories | Where-Object { $_.Name -eq 'Storage' -and $_.Status -eq 'Complete' }).Count | Should -Be 1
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

Describe 'Storage collection' {
    BeforeEach {
        Mock Get-Disk -ModuleName WinConfigWitness {
            [pscustomobject]@{
                Number = 1; UniqueId = 'disk-id'; FriendlyName = 'Disk'; SerialNumber = 'serial'
                BusType = 'SATA'; PartitionStyle = 'GPT'; Size = [uint64]1000
                LogicalSectorSize = 512; PhysicalSectorSize = 4096; IsOffline = $false; IsReadOnly = $false
            }
        }
        Mock Get-Partition -ModuleName WinConfigWitness {
            [pscustomobject]@{
                DiskNumber = 1; Offset = [uint64]100; Size = [uint64]900; Guid = 'partition-guid'
                Type = 'Basic'; GptType = 'basic'; MbrType = $null; DriveLetter = 'D'
                AccessPaths = @('D:\', '\\?\Volume{partition-guid}\')
                IsHidden = $false; IsActive = $false; IsOffline = $false; IsReadOnly = $false
            }
        }
        Mock Get-Volume -ModuleName WinConfigWitness {
            [pscustomobject]@{
                UniqueId = '\\?\Volume{partition-guid}\'; DriveLetter = 'D'; FileSystemLabel = 'Data'
                FileSystem = 'NTFS'; AllocationUnitSize = 4096; DriveType = 'Fixed'
                Size = [uint64]900; SizeRemaining = [uint64]500
            }
        }
    }

    It 'detects volume changes without treating free-space changes as drift' {
        $reference = Get-WCWSnapshot -Category Storage
        $reference.Categories[0].Status | Should -Be 'Complete'
        $reference.Categories[0].Records.Count | Should -Be 3
        Mock Get-Volume -ModuleName WinConfigWitness {
            [pscustomobject]@{
                UniqueId = '\\?\Volume{partition-guid}\'; DriveLetter = 'D'; FileSystemLabel = 'Archive'
                FileSystem = 'NTFS'; AllocationUnitSize = 4096; DriveType = 'Fixed'
                Size = [uint64]900; SizeRemaining = [uint64]400
            }
        }
        $current = Get-WCWSnapshot -Category Storage
        $changes = @(Compare-WCWSnapshot -Reference $reference -Difference $current)
        $changes.Count | Should -Be 1
        $changes[0].Type | Should -Be 'Volume'
        $changes[0].Property | Should -Be 'FileSystemLabel'
        $changes[0].ReferenceValue | Should -Be 'Data'
        $changes[0].DifferenceValue | Should -Be 'Archive'
    }

    It 'does not report drift when disk numbers or access-path order change' {
        $reference = Get-WCWSnapshot -Category Storage
        Mock Get-Disk -ModuleName WinConfigWitness {
            [pscustomobject]@{
                Number = 7; UniqueId = 'disk-id'; FriendlyName = 'Disk'; SerialNumber = 'serial'
                BusType = 'SATA'; PartitionStyle = 'GPT'; Size = [uint64]1000
                LogicalSectorSize = 512; PhysicalSectorSize = 4096; IsOffline = $false; IsReadOnly = $false
            }
        }
        Mock Get-Partition -ModuleName WinConfigWitness {
            [pscustomobject]@{
                DiskNumber = 7; Offset = [uint64]100; Size = [uint64]900; Guid = 'partition-guid'
                Type = 'Basic'; GptType = 'basic'; MbrType = $null; DriveLetter = 'D'
                AccessPaths = @('\\?\Volume{partition-guid}\', 'D:\')
                IsHidden = $false; IsActive = $false; IsOffline = $false; IsReadOnly = $false
            }
        }
        $current = Get-WCWSnapshot -Category Storage
        @(Compare-WCWSnapshot -Reference $reference -Difference $current).Count | Should -Be 0
    }

    It 'marks storage unavailable when a disk identity is missing' {
        Mock Get-Disk -ModuleName WinConfigWitness {
            [pscustomobject]@{ Number = 1; UniqueId = '' }
        }
        $snapshot = Get-WCWSnapshot -Category Storage
        $snapshot.Categories[0].Status | Should -Be 'Failed'
        $snapshot.Categories[0].Error | Should -Match 'no unique ID'
        $snapshot.Categories[0].Records.Count | Should -Be 0
    }

    It 'marks storage unavailable when a partition references an unknown disk' {
        Mock Get-Partition -ModuleName WinConfigWitness {
            [pscustomobject]@{ DiskNumber = 9 }
        }
        $snapshot = Get-WCWSnapshot -Category Storage
        $snapshot.Categories[0].Status | Should -Be 'Failed'
        $snapshot.Categories[0].Error | Should -Match 'unknown disk'
        $snapshot.Categories[0].Records.Count | Should -Be 0
    }

    It 'marks storage unavailable when a volume identity is missing' {
        Mock Get-Volume -ModuleName WinConfigWitness {
            [pscustomobject]@{ UniqueId = ''; DriveLetter = 'D' }
        }
        $snapshot = Get-WCWSnapshot -Category Storage
        $snapshot.Categories[0].Status | Should -Be 'Failed'
        $snapshot.Categories[0].Error | Should -Match 'no unique ID'
        $snapshot.Categories[0].Records.Count | Should -Be 0
    }

    It 'marks storage unavailable when collection fails' {
        Mock Get-Volume -ModuleName WinConfigWitness { throw 'Access denied' }
        $snapshot = Get-WCWSnapshot -Category Storage
        $snapshot.Categories[0].Status | Should -Be 'Failed'
        $snapshot.Categories[0].Error | Should -Match 'Access denied'
        $snapshot.Categories[0].Records.Count | Should -Be 0
    }
}

Describe 'Application collection' {
    BeforeEach {
        Mock Get-WCWUninstallEntry -ModuleName WinConfigWitness {
            [pscustomobject]@{
                Id = 'LocalMachine|Registry64|example'; Scope = 'LocalMachine'; RegistryView = 'Registry64'
                DisplayName = 'Example'; DisplayVersion = '1.0'; Publisher = 'Vendor'
                InstallDate = '20260101'; InstallLocation = 'C:\Example'; SystemComponent = 0
            }
        }
    }

    It 'reports application version changes' {
        $reference = Get-WCWSnapshot -Category Applications
        $reference.Categories[0].Status | Should -Be 'Complete'
        Mock Get-WCWUninstallEntry -ModuleName WinConfigWitness {
            [pscustomobject]@{
                Id = 'LocalMachine|Registry64|example'; Scope = 'LocalMachine'; RegistryView = 'Registry64'
                DisplayName = 'Example'; DisplayVersion = '2.0'; Publisher = 'Vendor'
                InstallDate = '20260101'; InstallLocation = 'C:\Example'; SystemComponent = 0
            }
        }
        $changes = @(Compare-WCWSnapshot -Reference $reference -Difference (Get-WCWSnapshot -Category Applications))
        $changes.Count | Should -Be 1
        $changes[0].Property | Should -Be 'DisplayVersion'
        $changes[0].ReferenceValue | Should -Be '1.0'
        $changes[0].DifferenceValue | Should -Be '2.0'
    }

    It 'marks the category failed when the uninstall inventory cannot be read' {
        Mock Get-WCWUninstallEntry -ModuleName WinConfigWitness { throw 'Access denied' }
        $snapshot = Get-WCWSnapshot -Category Applications
        $snapshot.Categories[0].Status | Should -Be 'Failed'
        $snapshot.Categories[0].Error | Should -Match 'Access denied'
        $snapshot.Categories[0].Records.Count | Should -Be 0
    }
}

Describe 'Operating system collection' {
    BeforeEach {
        Mock Get-CimInstance -ModuleName WinConfigWitness -ParameterFilter { $ClassName -eq 'Win32_OperatingSystem' } {
            [pscustomobject]@{
                Caption = 'Windows Server'; Version = '10.0.20348'; BuildNumber = '20348'; OSArchitecture = '64-bit'
                LastBootUpTime = [datetime]::SpecifyKind([datetime]'2026-01-02T03:04:05', [DateTimeKind]::Utc)
            }
        }
        Mock Get-CimInstance -ModuleName WinConfigWitness -ParameterFilter { $ClassName -eq 'Win32_QuickFixEngineering' } {
            [pscustomobject]@{ HotFixID = 'KB123'; Description = 'Security Update'; InstalledOn = [datetime]'2026-01-01' }
        }
        Mock Get-WCWWindowsVersionInfo -ModuleName WinConfigWitness {
            [pscustomobject]@{ DisplayVersion = '21H2'; ReleaseId = '2009'; EditionId = 'Server'; UpdateBuildRevision = 1234 }
        }
    }

    It 'captures the full OS build, last boot in UTC and hotfix date' {
        $snapshot = Get-WCWSnapshot -Category OperatingSystem
        $snapshot.Categories[0].Status | Should -Be 'Complete'
        $system = @($snapshot.Categories[0].Records | Where-Object Type -eq OperatingSystem)[0]
        $hotfix = @($snapshot.Categories[0].Records | Where-Object Type -eq Hotfix)[0]
        $system.Properties.FullBuild | Should -Be '20348.1234'
        $system.Properties.LastBootUpTimeUtc | Should -Be '2026-01-02T03:04:05.0000000Z'
        $hotfix.Id | Should -Be 'KB123'
        $hotfix.Properties.InstalledOn | Should -Be '2026-01-01'
    }

    It 'does not invent a full build when the revision is unavailable' {
        Mock Get-WCWWindowsVersionInfo -ModuleName WinConfigWitness {
            [pscustomobject]@{ DisplayVersion = $null; ReleaseId = $null; EditionId = 'Server'; UpdateBuildRevision = $null }
        }
        $snapshot = Get-WCWSnapshot -Category OperatingSystem
        $system = @($snapshot.Categories[0].Records | Where-Object Type -eq OperatingSystem)[0]
        $system.Properties.BuildNumber | Should -Be '20348'
        $system.Properties.FullBuild | Should -BeNullOrEmpty
    }

    It 'reports a changed boot time and update revision' {
        $reference = Get-WCWSnapshot -Category OperatingSystem
        Mock Get-CimInstance -ModuleName WinConfigWitness -ParameterFilter { $ClassName -eq 'Win32_OperatingSystem' } {
            [pscustomobject]@{
                Caption = 'Windows Server'; Version = '10.0.20348'; BuildNumber = '20348'; OSArchitecture = '64-bit'
                LastBootUpTime = [datetime]::SpecifyKind([datetime]'2026-01-03T03:04:05', [DateTimeKind]::Utc)
            }
        }
        Mock Get-WCWWindowsVersionInfo -ModuleName WinConfigWitness {
            [pscustomobject]@{ DisplayVersion = '21H2'; ReleaseId = '2009'; EditionId = 'Server'; UpdateBuildRevision = 1235 }
        }
        $changes = @(Compare-WCWSnapshot -Reference $reference -Difference (Get-WCWSnapshot -Category OperatingSystem))
        $changes.Count | Should -Be 3
        @($changes | Where-Object Property -eq LastBootUpTimeUtc).Count | Should -Be 1
        @($changes | Where-Object { $_.Property -eq 'FullBuild' -and $_.DifferenceValue -eq '20348.1235' }).Count | Should -Be 1
        @($changes | Where-Object Property -eq UpdateBuildRevision).Count | Should -Be 1
    }

    It 'fails the category if hotfix collection fails after reading the OS' {
        Mock Get-CimInstance -ModuleName WinConfigWitness -ParameterFilter { $ClassName -eq 'Win32_QuickFixEngineering' } { throw 'Access denied' }
        $snapshot = Get-WCWSnapshot -Category OperatingSystem
        $snapshot.Categories[0].Status | Should -Be 'Failed'
        $snapshot.Categories[0].Error | Should -Match 'Access denied'
        $snapshot.Categories[0].Records.Count | Should -Be 0
    }
}

Describe '.NET collection' {
    BeforeEach {
        Mock Get-WCWDotNetFrameworkRecord -ModuleName WinConfigWitness {
            [pscustomobject]@{ Type = 'DotNetFramework'; Id = 'v4\Full'; Properties = [pscustomobject]@{ Version = '4.8'; Release = 528040; ServicePack = $null } }
        }
        Mock Get-WCWDotNetRuntimeRoot -ModuleName WinConfigWitness { Join-Path $TestDrive 'dotnet' }
        $null = New-Item -ItemType Directory -Path (Join-Path $TestDrive 'dotnet\shared\Microsoft.NETCore.App\8.0.1') -Force
    }

    It 'captures framework versions and detects additional runtime versions' {
        $reference = Get-WCWSnapshot -Category DotNet
        $reference.Categories[0].Status | Should -Be 'Complete'
        @($reference.Categories[0].Records | Where-Object Type -eq DotNetFramework).Count | Should -Be 1
        @($reference.Categories[0].Records | Where-Object Type -eq DotNetRuntime).Count | Should -Be 1
        $null = New-Item -ItemType Directory -Path (Join-Path $TestDrive 'dotnet\shared\Microsoft.NETCore.App\8.0.2') -Force
        $changes = @(Compare-WCWSnapshot -Reference $reference -Difference (Get-WCWSnapshot -Category DotNet))
        $changes.Count | Should -Be 1
        $changes[0].Type | Should -Be 'DotNetRuntime'
        $changes[0].ChangeType | Should -Be 'Added'
        $changes[0].DifferenceValue.Properties.Version | Should -Be '8.0.2'
    }

    It 'does not report a successful inventory when framework collection fails' {
        Mock Get-WCWDotNetFrameworkRecord -ModuleName WinConfigWitness { throw 'Access denied' }
        $snapshot = Get-WCWSnapshot -Category DotNet
        $snapshot.Categories[0].Status | Should -Be 'Failed'
        $snapshot.Categories[0].Error | Should -Match 'Access denied'
        $snapshot.Categories[0].Records.Count | Should -Be 0
    }

    It 'maps framework release thresholds without claiming an exact future version' {
        InModuleScope WinConfigWitness {
            Get-WCWDotNetFrameworkVersion -Release 533320 | Should -Be '4.8.1 or later'
            Get-WCWDotNetFrameworkVersion -Release 533319 | Should -Be '4.8'
            Get-WCWDotNetFrameworkVersion -Release 378389 | Should -Be '4.5'
            Get-WCWDotNetFrameworkVersion -Release 378388 | Should -BeNullOrEmpty
        }
    }

    It 'fails rather than omitting a runtime directory that cannot be read' {
        Mock Get-ChildItem -ModuleName WinConfigWitness -ParameterFilter { $LiteralPath -like '*shared' } { throw 'Access denied' }
        $snapshot = Get-WCWSnapshot -Category DotNet
        $snapshot.Categories[0].Status | Should -Be 'Failed'
        $snapshot.Categories[0].Error | Should -Match 'Access denied'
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
