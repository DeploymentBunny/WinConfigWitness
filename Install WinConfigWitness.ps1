[CmdletBinding(SupportsShouldProcess = $true, DefaultParameterSetName = 'Scope')]
param(
    [Parameter(ParameterSetName = 'Scope')]
    [ValidateSet('CurrentUser', 'AllUsers')]
    [string] $Scope = 'CurrentUser',

    [Parameter(Mandatory, ParameterSetName = 'Path')]
    [ValidateNotNullOrEmpty()]
    [string] $InstallPath
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = 'Stop'

function Test-WCWIdenticalModule {
    param([string] $Source, [string] $Target)

    if (-not (Test-Path -LiteralPath $Target -PathType Container)) {
        return $false
    }
    $sourcePrefix = $Source.TrimEnd('\') + '\'
    $targetPrefix = $Target.TrimEnd('\') + '\'
    $sourceFiles = @(Get-ChildItem -LiteralPath $Source -File -Recurse -Force)
    $targetFiles = @(Get-ChildItem -LiteralPath $Target -File -Recurse -Force)
    if ($sourceFiles.Count -ne $targetFiles.Count) {
        return $false
    }
    $targetHashes = @{}
    foreach ($file in $targetFiles) {
        $relativePath = $file.FullName.Substring($targetPrefix.Length)
        $targetHashes[$relativePath] = (Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash
    }
    foreach ($file in $sourceFiles) {
        $relativePath = $file.FullName.Substring($sourcePrefix.Length)
        if (-not $targetHashes.ContainsKey($relativePath) -or
            $targetHashes[$relativePath] -ne (Get-FileHash -LiteralPath $file.FullName -Algorithm SHA256).Hash) {
            return $false
        }
    }
    return $true
}

if ($PSCmdlet.ParameterSetName -eq 'Path') {
    $provider = $null
    $drive = $null
    $root = $ExecutionContext.SessionState.Path.GetUnresolvedProviderPathFromPSPath(
        $InstallPath, [ref]$provider, [ref]$drive
    )
    if ($provider.Name -ne 'FileSystem') {
        throw 'InstallPath must be a filesystem path.'
    }
    $roots = @($root)
}
elseif ($Scope -eq 'AllUsers') {
    if ([string]::IsNullOrWhiteSpace($env:ProgramFiles)) {
        throw 'ProgramFiles is not available; specify an installation path.'
    }
    $roots = @(
        (Join-Path $env:ProgramFiles 'WindowsPowerShell\Modules')
        (Join-Path $env:ProgramFiles 'PowerShell\Modules')
    )
}
else {
    $documents = [Environment]::GetFolderPath('MyDocuments')
    if ([string]::IsNullOrWhiteSpace($documents)) {
        throw 'The current user Documents folder is not available; specify an installation path.'
    }
    $roots = @(
        (Join-Path $documents 'WindowsPowerShell\Modules')
        (Join-Path $documents 'PowerShell\Modules')
    )
}

$plans = foreach ($name in @('WinConfigWitness', 'WinConfigWitnessUI')) {
    $source = Join-Path (Join-Path $PSScriptRoot 'Modules') $name
    $manifestPath = Join-Path $source "$name.psd1"
    $manifest = Test-ModuleManifest -Path $manifestPath -ErrorAction Stop
    foreach ($root in $roots) {
        $target = Join-Path (Join-Path $root $name) $manifest.Version.ToString()
        $sourcePrefix = [IO.Path]::GetFullPath($source).TrimEnd('\') + '\'
        if ([IO.Path]::GetFullPath($target).StartsWith($sourcePrefix, [StringComparison]::OrdinalIgnoreCase)) {
            throw "Installation target '$target' is inside the source module."
        }
        $alreadyInstalled = $false
        if (Test-Path -LiteralPath $target) {
            if (-not (Test-WCWIdenticalModule -Source $source -Target $target)) {
                throw "Installation target '$target' already exists with different contents. Existing versions are not overwritten."
            }
            $alreadyInstalled = $true
        }
        [pscustomobject]@{
            Name = $name
            Version = $manifest.Version.ToString()
            Source = $source
            Root = $root
            Target = $target
            AlreadyInstalled = $alreadyInstalled
        }
    }
}

foreach ($plan in $plans) {
    if ($plan.AlreadyInstalled) {
        [pscustomobject]@{
            Module = $plan.Name
            Version = $plan.Version
            Path = $plan.Target
            Status = 'AlreadyInstalled'
        }
        continue
    }
    if (-not $PSCmdlet.ShouldProcess($plan.Target, "Install $($plan.Name) $($plan.Version)")) {
        continue
    }

    $null = New-Item -ItemType Directory -Path $plan.Root -Force
    $staging = Join-Path $plan.Root ('.wcw-install-' + [guid]::NewGuid().ToString('N'))
    $createdStaging = $false
    try {
        $null = New-Item -ItemType Directory -Path $staging
        $createdStaging = $true
        Copy-Item -LiteralPath $plan.Source -Destination $staging -Recurse
        $stagedModule = Join-Path $staging $plan.Name
        $null = Test-ModuleManifest -Path (Join-Path $stagedModule "$($plan.Name).psd1") -ErrorAction Stop
        $null = New-Item -ItemType Directory -Path (Join-Path $plan.Root $plan.Name) -Force
        for ($attempt = 1; ; $attempt++) {
            try {
                [IO.Directory]::Move($stagedModule, $plan.Target)
                break
            }
            catch [System.Management.Automation.MethodInvocationException] {
                $inner = $_.Exception.InnerException
                if ($attempt -ge 5 -or $inner -isnot [IO.IOException] -or
                    ($inner.HResult -band 65535) -notin @(5, 32, 33)) {
                    throw
                }
                Write-Verbose "Installation files are temporarily locked; retrying ($attempt of 4)."
                Start-Sleep -Milliseconds 250
            }
        }
        [pscustomobject]@{
            Module = $plan.Name
            Version = $plan.Version
            Path = $plan.Target
            Status = 'Installed'
        }
    }
    finally {
        if ($createdStaging -and (Test-Path -LiteralPath $staging)) {
            Remove-Item -LiteralPath $staging -Recurse -Force
        }
    }
}