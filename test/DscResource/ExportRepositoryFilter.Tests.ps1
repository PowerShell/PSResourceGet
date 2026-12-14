# Copyright (c) Microsoft Corporation.
# Licensed under the MIT License.

Describe 'DSC repository export filters' -Tags 'CI' {
    BeforeAll {
        $dsc = if ($env:DSC_ROOT) {
            Get-Command (Join-Path $env:DSC_ROOT 'dsc') -ErrorAction Stop
        }
        else {
            Get-Command dsc -CommandType Application -ErrorAction Stop
        }
        $originalPath = $env:PATH
        $resourceDirectory = Join-Path $TestDrive 'dsc'
        New-Item -ItemType Directory -Path $resourceDirectory | Out-Null
        Copy-Item "$PSScriptRoot/../../src/dsc/*" -Destination $resourceDirectory
        $fixture = @'
function Get-PSResourceRepository {
    param([string]$Name)
    'FirstRepo', 'SecondRepo' | ForEach-Object {
        if (!$Name -or $_ -eq $Name) {
            [pscustomobject]@{ Name = $_; Uri = 'https://example.org'; Trusted = $true; Priority = 50; ApiVersion = 'V3' }
        }
    }
}
function Get-PSResource {
    param([string]$Scope)
    if ($Scope -eq 'AllUsers') {
        [pscustomobject]@{ Name = 'SecondAllUsers'; Version = '2.0.0'; Repository = 'SecondRepo' }
    }
    else {
        [pscustomobject]@{ Name = 'FirstCurrentUser'; Version = '1.0.1'; Repository = 'FirstRepo' }
        [pscustomobject]@{ Name = 'SecondCurrentUser'; Version = '2.0.1'; Repository = 'SecondRepo' }
    }
}
'@
        Set-Content -LiteralPath (Join-Path $resourceDirectory 'Fixture.psm1') -Value $fixture
        New-ModuleManifest -Path (Join-Path $resourceDirectory 'Microsoft.PowerShell.PSResourceGet.psd1') `
            -RootModule 'Fixture.psm1' -ModuleVersion '1.0' -FunctionsToExport 'Get-PSResourceRepository', 'Get-PSResource'
        $env:PATH = "$resourceDirectory$([IO.Path]::PathSeparator)$originalPath"

        function Invoke-TestExport {
            param([string]$Resource, [string[]]$Options)
            $json = & $dsc resource export --resource "Microsoft.PowerShell.PSResourceGet/$Resource" @Options -o json
            $LASTEXITCODE | Should -Be 0
            ($json | ConvertFrom-Json).resources | ForEach-Object { $_.properties }
        }
    }

    AfterAll {
        if ($originalPath) {
            $env:PATH = $originalPath
        }
    }

    It 'Filters Repository exports by name' {
        $repositories = @(Invoke-TestExport Repository @('--input', '{"name":"SecondRepo"}'))
        $repositories.Count | Should -Be 1
        $repositories[0].name | Should -BeExactly 'SecondRepo'
    }

    It 'Filters PSResourceList exports by repository across both scopes' {
        $lists = @(Invoke-TestExport PSResourceList @('--input', '{"repositoryName":"SecondRepo"}'))
        $lists.Count | Should -Be 1
        $lists[0].repositoryName | Should -BeExactly 'SecondRepo'
        $lists[0].resources.name | Should -Be 'SecondAllUsers', 'SecondCurrentUser'
    }

    It 'Returns no instances for a repository filter that has no exact match' {
        @(Invoke-TestExport Repository @('--input', '{"name":"First*"}')).Count | Should -Be 0
        @(Invoke-TestExport PSResourceList @('--input', '{"repositoryName":"MissingRepo"}')).Count | Should -Be 0
    }

    It 'Exports only the matching repository when one scope is empty' {
        $lists = @(Invoke-TestExport PSResourceList @('--input', '{"repositoryName":"FirstRepo"}'))
        $lists.Count | Should -Be 1
        $lists[0].repositoryName | Should -BeExactly 'FirstRepo'
        $lists[0].resources.name | Should -BeExactly 'FirstCurrentUser'
    }

    It 'Exports all repository instances without a filter' {
        @(Invoke-TestExport Repository).Count | Should -Be 2
        @(Invoke-TestExport PSResourceList).Count | Should -Be 2
    }
}
