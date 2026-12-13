BeforeAll {
    $installer = Join-Path $PSScriptRoot '..\Install WinConfigWitness.ps1'
    $coreManifest = Test-ModuleManifest (Join-Path $PSScriptRoot '..\Modules\WinConfigWitness\WinConfigWitness.psd1')
    $uiManifest = Test-ModuleManifest (Join-Path $PSScriptRoot '..\Modules\WinConfigWitnessUI\WinConfigWitnessUI.psd1')
}

Describe 'Install-WConfigWitness' {
    BeforeEach {
        $destination = Join-Path $TestDrive ([guid]::NewGuid().ToString('N'))
    }

    It 'installs both versioned modules from a different working directory' {
        Push-Location $TestDrive
        try {
            $installed = @(& $installer -InstallPath $destination -Confirm:$false)
        }
        finally {
            Pop-Location
        }
        $installed.Count | Should -Be 2
        $corePath = Join-Path $destination "WinConfigWitness\$($coreManifest.Version)\WinConfigWitness.psd1"
        $uiPath = Join-Path $destination "WinConfigWitnessUI\$($uiManifest.Version)\WinConfigWitnessUI.psd1"
        Test-Path -LiteralPath $corePath | Should -BeTrue
        Test-Path -LiteralPath $uiPath | Should -BeTrue
        Test-Path -LiteralPath (Join-Path (Split-Path $uiPath) 'Public') -PathType Container | Should -BeTrue
        Test-Path -LiteralPath (Join-Path (Split-Path $uiPath) 'Private') -PathType Container | Should -BeTrue

        $core = $null
        $ui = $null
        try {
            $core = Import-Module $corePath -Force -PassThru
            $ui = Import-Module $uiPath -Force -PassThru
            foreach ($name in @('Get-WCWSnapshot', 'Export-WCWSnapshot', 'Import-WCWSnapshot', 'Compare-WCWSnapshot')) {
                $core.ExportedFunctions.Keys -ccontains $name | Should -BeTrue
            }
            $ui.Name | Should -Be 'WinConfigWitnessUI'
            $snapshot = Get-WCWSnapshot -Category Services
            $snapshot.Categories[0].Status | Should -Be 'Complete'
        }
        finally {
            if ($core) { Remove-Module -ModuleInfo $core }
            if ($ui) { Remove-Module -ModuleInfo $ui }
        }
    }

    It 'leaves identical installed versions in place on subsequent runs' {
        $first = @(& $installer -InstallPath $destination -Confirm:$false)
        $second = @(& $installer -InstallPath $destination -Confirm:$false)
        @($first | Where-Object Status -eq 'Installed').Count | Should -Be 2
        @($second | Where-Object Status -eq 'AlreadyInstalled').Count | Should -Be 2
    }

    It 'installs a missing module when the other module is already installed' {
        $uiParent = Join-Path $destination 'WinConfigWitnessUI'
        $null = New-Item -ItemType Directory -Path $uiParent -Force
        $uiSource = Join-Path $PSScriptRoot '..\Modules\WinConfigWitnessUI'
        Copy-Item -LiteralPath $uiSource -Destination (Join-Path $uiParent $uiManifest.Version.ToString()) -Recurse
        $result = @(& $installer -InstallPath $destination -Confirm:$false)
        @($result | Where-Object { $_.Module -eq 'WinConfigWitness' -and $_.Status -eq 'Installed' }).Count | Should -Be 1
        @($result | Where-Object { $_.Module -eq 'WinConfigWitnessUI' -and $_.Status -eq 'AlreadyInstalled' }).Count | Should -Be 1
    }

    It 'rejects an existing version before installing either module' {
        $existing = Join-Path $destination "WinConfigWitnessUI\$($uiManifest.Version)"
        $null = New-Item -ItemType Directory -Path $existing -Force
        $sentinel = Join-Path $existing 'keep.txt'
        Set-Content -LiteralPath $sentinel -Value 'preserve'
        { & $installer -InstallPath $destination -Confirm:$false } | Should -Throw '*already exists*'
        Get-Content -LiteralPath $sentinel | Should -Be 'preserve'
        Test-Path -LiteralPath (Join-Path $destination 'WinConfigWitness') | Should -BeFalse
    }

    It 'previews without creating the installation directory' {
        & $installer -InstallPath $destination -WhatIf
        Test-Path -LiteralPath $destination | Should -BeFalse
    }

    It 'rejects installation into the source module directory' {
        $sourceModules = Join-Path $PSScriptRoot '..\Modules'
        { & $installer -InstallPath $sourceModules -Confirm:$false } | Should -Throw '*inside the source module*'
    }
}
