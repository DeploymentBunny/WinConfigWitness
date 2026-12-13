function Get-WCWDotNetFrameworkVersion {
    param([int] $Release)

    switch ($Release) {
        { $_ -ge 533320 } { '4.8.1 or later'; break }
        { $_ -ge 528040 } { '4.8'; break }
        { $_ -ge 461808 } { '4.7.2'; break }
        { $_ -ge 461308 } { '4.7.1'; break }
        { $_ -ge 460798 } { '4.7'; break }
        { $_ -ge 394802 } { '4.6.2'; break }
        { $_ -ge 394254 } { '4.6.1'; break }
        { $_ -ge 393295 } { '4.6'; break }
        { $_ -ge 379893 } { '4.5.2'; break }
        { $_ -ge 378675 } { '4.5.1'; break }
        { $_ -ge 378389 } { '4.5'; break }
    }
}
