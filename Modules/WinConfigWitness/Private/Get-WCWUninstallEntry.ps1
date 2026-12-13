function Get-WCWUninstallEntry {
    $views = if ([Environment]::Is64BitOperatingSystem) {
        @([Microsoft.Win32.RegistryView]::Registry64, [Microsoft.Win32.RegistryView]::Registry32)
    }
    else {
        @([Microsoft.Win32.RegistryView]::Default)
    }
    $identity = [System.Security.Principal.WindowsIdentity]::GetCurrent()
    try {
        if ($null -eq $identity.User) { throw 'The current user SID is unavailable.' }
        $userSid = $identity.User.Value
    }
    finally {
        $identity.Dispose()
    }
    $sources = @(
        foreach ($view in $views) {
            [pscustomobject]@{ Hive = [Microsoft.Win32.RegistryHive]::LocalMachine; View = $view; Scope = 'LocalMachine' }
        }
        [pscustomobject]@{ Hive = [Microsoft.Win32.RegistryHive]::CurrentUser; View = $views[0]; Scope = "CurrentUser:$userSid" }
    )
    $options = [Microsoft.Win32.RegistryValueOptions]::DoNotExpandEnvironmentNames
    foreach ($source in $sources) {
        $base = [Microsoft.Win32.RegistryKey]::OpenBaseKey($source.Hive, $source.View)
        try {
            $uninstall = $base.OpenSubKey('SOFTWARE\Microsoft\Windows\CurrentVersion\Uninstall')
            if ($null -eq $uninstall) {
                if ($source.Hive -eq [Microsoft.Win32.RegistryHive]::LocalMachine) {
                    throw "Uninstall registry key is missing for $($source.Scope) $($source.View)."
                }
                continue
            }
            try {
                foreach ($name in $uninstall.GetSubKeyNames()) {
                    $entry = $uninstall.OpenSubKey($name)
                    if ($null -eq $entry) {
                        throw "Uninstall entry '$name' disappeared during collection."
                    }
                    try {
                        $displayName = $entry.GetValue('DisplayName', $null, $options)
                        if ([string]::IsNullOrWhiteSpace([string]$displayName)) { continue }
                        [pscustomobject]@{
                            Id = '{0}|{1}|{2}' -f $source.Scope, $source.View, $name
                            Scope = $source.Scope
                            RegistryView = [string]$source.View
                            DisplayName = $displayName
                            DisplayVersion = $entry.GetValue('DisplayVersion', $null, $options)
                            Publisher = $entry.GetValue('Publisher', $null, $options)
                            InstallDate = $entry.GetValue('InstallDate', $null, $options)
                            InstallLocation = $entry.GetValue('InstallLocation', $null, $options)
                            SystemComponent = $entry.GetValue('SystemComponent', $null, $options)
                        }
                    }
                    finally {
                        $entry.Dispose()
                    }
                }
            }
            finally {
                $uninstall.Dispose()
            }
        }
        finally {
            $base.Dispose()
        }
    }
}
