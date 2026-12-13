function Get-WCWNetworkRecord {
    $adapters = @(Get-NetAdapter -ErrorAction Stop)
    $interfaces = @(Get-NetIPInterface -ErrorAction Stop)
    $addresses = @(Get-NetIPAddress -ErrorAction Stop)
    $dns = @(Get-DnsClientServerAddress -ErrorAction Stop)
    $routes = @(Get-NetRoute -ErrorAction Stop | Where-Object {
        $_.DestinationPrefix -in @('0.0.0.0/0', '::/0')
    })

    foreach ($adapter in $adapters) {
        $id = [string]$adapter.InterfaceGuid
        if ([string]::IsNullOrWhiteSpace($id)) {
            throw "Network adapter '$($adapter.Name)' has no interface GUID."
        }
        New-WCWRecord -Type 'Adapter' -Id $id -Properties ([ordered]@{
            Name = $adapter.Name
            Description = $adapter.InterfaceDescription
            MacAddress = $adapter.MacAddress
        })

        foreach ($family in @('IPv4', 'IPv6')) {
            $interface = @($interfaces | Where-Object {
                $_.InterfaceIndex -eq $adapter.InterfaceIndex -and [string]$_.AddressFamily -eq $family
            })
            if ($interface.Count -gt 1) {
                throw "Multiple $family interfaces found for adapter '$($adapter.Name)'."
            }
            if ($interface.Count -eq 0) { continue }

            $ipAddresses = @($addresses | Where-Object {
                $_.InterfaceIndex -eq $adapter.InterfaceIndex -and [string]$_.AddressFamily -eq $family
            } | ForEach-Object {
                '{0}/{1} ({2}, {3})' -f $_.IPAddress, $_.PrefixLength, $_.PrefixOrigin, $_.SuffixOrigin
            } | Sort-Object)
            $dnsFamily = if ($family -eq 'IPv4') { 2 } else { 23 }
            $dnsEntries = @($dns | Where-Object {
                $_.InterfaceIndex -eq $adapter.InterfaceIndex -and $_.AddressFamily -eq $dnsFamily
            })
            if ($dnsEntries.Count -ne 1) {
                throw "Expected one $family DNS configuration for adapter '$($adapter.Name)'; found $($dnsEntries.Count)."
            }
            $dnsServers = @($dnsEntries[0].ServerAddresses)
            $defaultRoutes = @($routes | Where-Object {
                $_.InterfaceIndex -eq $adapter.InterfaceIndex -and [string]$_.AddressFamily -eq $family
            } | ForEach-Object {
                '{0} (metric {1})' -f $_.NextHop, $_.RouteMetric
            } | Sort-Object)

            New-WCWRecord -Type 'IPInterface' -Id "$id|$family" -Properties ([ordered]@{
                Dhcp = [string]$interface[0].Dhcp
                AutomaticMetric = [string]$interface[0].AutomaticMetric
                InterfaceMetric = $interface[0].InterfaceMetric
                NlMtu = $interface[0].NlMtu
                IPAddresses = $ipAddresses
                DnsServers = $dnsServers
                DefaultRoutes = $defaultRoutes
            })
        }
    }
}
