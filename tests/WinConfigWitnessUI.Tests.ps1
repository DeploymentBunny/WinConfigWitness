BeforeAll {
    $uiSource = Join-Path $PSScriptRoot '..\Modules\WinConfigWitnessUI'
}

Describe 'WinConfigWitnessUI module structure' {
    It 'loads individual public and private files while exporting only manifest-approved public functions' {
        $modulePath = Join-Path $TestDrive 'WinConfigWitnessUI'
        Copy-Item -LiteralPath $uiSource -Destination $modulePath -Recurse -Force
        $manifestPath = Join-Path $modulePath 'WinConfigWitnessUI.psd1'
        $manifest = Get-Content -LiteralPath $manifestPath -Raw
        $manifest = $manifest.Replace('FunctionsToExport = @()', "FunctionsToExport = @('Get-WCWUITestValue')")
        Set-Content -LiteralPath $manifestPath -Value $manifest -Encoding UTF8
        Set-Content -LiteralPath (Join-Path $modulePath 'Private\Get-WCWUIPrivateValue.ps1') -Value "function Get-WCWUIPrivateValue { 'private value' }"
        Set-Content -LiteralPath (Join-Path $modulePath 'Public\Get-WCWUITestValue.ps1') -Value 'function Get-WCWUITestValue { Get-WCWUIPrivateValue }'
        Set-Content -LiteralPath (Join-Path $modulePath 'Public\Get-WCWUIUnlistedValue.ps1') -Value "function Get-WCWUIUnlistedValue { 'unlisted' }"

        $module = Import-Module $manifestPath -Force -PassThru
        try {
            Get-WCWUITestValue | Should -Be 'private value'
            $module.ExportedFunctions.Keys -ccontains 'Get-WCWUITestValue' | Should -BeTrue
            $module.ExportedFunctions.Keys -ccontains 'Get-WCWUIPrivateValue' | Should -BeFalse
            $module.ExportedFunctions.Keys -ccontains 'Get-WCWUIUnlistedValue' | Should -BeFalse
        }
        finally {
            Remove-Module -ModuleInfo $module
        }
    }

    It 'imports the current empty UI module without exporting commands' {
        $module = Import-Module (Join-Path $uiSource 'WinConfigWitnessUI.psd1') -Force -PassThru
        try {
            $module.ExportedFunctions.Count | Should -Be 0
        }
        finally {
            Remove-Module -ModuleInfo $module
        }
    }
}
