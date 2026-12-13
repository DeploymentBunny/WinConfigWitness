function Get-WCWDotNetFrameworkRecord {
    $view = if ([Environment]::Is64BitOperatingSystem) {
        [Microsoft.Win32.RegistryView]::Registry64
    }
    else {
        [Microsoft.Win32.RegistryView]::Default
    }
    $base = [Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]::LocalMachine, $view)
    try {
        $ndp = $base.OpenSubKey('SOFTWARE\Microsoft\NET Framework Setup\NDP')
        if ($null -eq $ndp) {
            throw '.NET Framework registry key is missing.'
        }
        try {
            foreach ($name in $ndp.GetSubKeyNames() | Where-Object { $_ -match '^v\d' }) {
                $versionKey = $ndp.OpenSubKey($name)
                if ($null -eq $versionKey) {
                    throw ".NET Framework registry key '$name' disappeared during collection."
                }
                try {
                    $profiles = @('')
                    $profiles += @($versionKey.GetSubKeyNames() | Where-Object { $_ -in @('Client', 'Full') })
                    foreach ($editionProfile in $profiles) {
                        $key = if ($editionProfile) { $versionKey.OpenSubKey($editionProfile) } else { $versionKey }
                        if ($null -eq $key) {
                            throw ".NET Framework profile '$name\$editionProfile' disappeared during collection."
                        }
                        try {
                            if ($key.GetValue('Install') -ne 1) { continue }
                            $version = $key.GetValue('Version')
                            if ([string]::IsNullOrWhiteSpace([string]$version)) {
                                throw ".NET Framework registry key '$name\$editionProfile' has no version."
                            }
                            $id = if ($editionProfile) { "$name\$editionProfile" } else { $name }
                            $release = $key.GetValue('Release')
                            $detectedVersion = if ($name -eq 'v4' -and $editionProfile -eq 'Full' -and $null -ne $release) {
                                Get-WCWDotNetFrameworkVersion -Release $release
                            }
                            else {
                                $null
                            }
                            New-WCWRecord -Type 'DotNetFramework' -Id $id -Properties ([ordered]@{
                                Version = $version
                                Release = $release
                                DetectedVersion = $detectedVersion
                                ServicePack = $key.GetValue('SP')
                            })
                        }
                        finally {
                            if ($editionProfile) { $key.Dispose() }
                        }
                    }
                }
                finally {
                    $versionKey.Dispose()
                }
            }
        }
        finally {
            $ndp.Dispose()
        }
    }
    finally {
        $base.Dispose()
    }
}
