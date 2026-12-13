function Get-WCWWindowsVersionInfo {
    $view = if ([Environment]::Is64BitOperatingSystem) {
        [Microsoft.Win32.RegistryView]::Registry64
    }
    else {
        [Microsoft.Win32.RegistryView]::Default
    }
    $base = [Microsoft.Win32.RegistryKey]::OpenBaseKey([Microsoft.Win32.RegistryHive]::LocalMachine, $view)
    try {
        $key = $base.OpenSubKey('SOFTWARE\Microsoft\Windows NT\CurrentVersion')
        if ($null -eq $key) {
            throw 'Windows version registry key is missing.'
        }
        try {
            [pscustomobject]@{
                DisplayVersion = $key.GetValue('DisplayVersion')
                ReleaseId = $key.GetValue('ReleaseId')
                EditionId = $key.GetValue('EditionID')
                UpdateBuildRevision = $key.GetValue('UBR')
            }
        }
        finally {
            $key.Dispose()
        }
    }
    finally {
        $base.Dispose()
    }
}
