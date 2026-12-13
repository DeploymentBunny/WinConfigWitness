function Get-WCWDotNetRuntimeRoot {
    $directories = @(
        $env:ProgramW6432
        [Environment]::GetFolderPath('ProgramFiles')
        [Environment]::GetFolderPath('ProgramFilesX86')
    )
    $roots = [System.Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
    foreach ($directory in $directories) {
        if ([string]::IsNullOrWhiteSpace($directory)) { continue }
        $null = $roots.Add((Join-Path $directory 'dotnet'))
        $null = $roots.Add((Join-Path $directory 'dotnet\x64'))
    }
    if ($roots.Count -eq 0) {
        throw 'Unable to resolve standard .NET runtime locations.'
    }
    $roots
}
