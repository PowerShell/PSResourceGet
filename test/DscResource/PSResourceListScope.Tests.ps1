# Copyright (c) Microsoft Corporation.
# Licensed under the MIT License.

Describe 'DSC PSResourceList scopes' -Tags 'CI' {
    It 'Keeps lookup, desired state and removal within the requested scope' {
        $resourceScript = (Resolve-Path "$PSScriptRoot/../../src/dsc/psresourceget.ps1").Path
        $probe = @'
param($ResourceScript)
$ErrorActionPreference = 'Stop'
$global:RemovalCalls = @()
$global:InstallCalls = @()
$fixture = New-Module -Name Microsoft.PowerShell.PSResourceGet -ScriptBlock {
    function Get-PSResourceRepository {
        param($Name)
        [pscustomobject]@{ Name = $Name; Trusted = $true }
    }
    function Get-PSResource {
        param($Scope, $Name, $Version)
        if ($Scope -eq 'AllUsers') {
            [pscustomobject]@{ Name = 'Sample'; Version = '1.0.0'; Repository = 'Fixture' }
        }
    }
    function Uninstall-PSResource {
        [CmdletBinding()]
        param($Name, $Scope)
        $global:RemovalCalls += "${Name}:${Scope}"
    }
    function Install-PSResource {
        [CmdletBinding()]
        param($Name, $Version, $Scope, $Repository, [switch]$TrustRepository, [switch]$Prerelease, [switch]$Reinstall)
        $global:InstallCalls += "${Name}:${Scope}"
    }
}
Import-Module $fixture
$explicit = '{"repositoryName":"Fixture","resources":[{"name":"Sample","scope":"CurrentUser"}]}'
$omitted = '{"repositoryName":"Fixture","resources":[{"name":"Sample"}]}'
$both = '{"repositoryName":"Fixture","resources":[{"name":"Sample","scope":"AllUsers","_exist":false},{"name":"Sample","scope":"CurrentUser","_exist":false}]}'
$wrongScope = & $ResourceScript -ResourceType psresourcelist -Operation get -stdinput $explicit | ConvertFrom-Json
$anyScope = & $ResourceScript -ResourceType psresourcelist -Operation get -stdinput $omitted | ConvertFrom-Json
if ($wrongScope.resources[0]._exist -or !$anyScope.resources[0]._exist) {
    throw 'Explicit and omitted scopes must resolve differently.'
}
$missing = '{"repositoryName":"Fixture","resources":[{"name":"Missing","scope":"AllUsers"}]}'
$missingState = & $ResourceScript -ResourceType psresourcelist -Operation get -stdinput $missing | ConvertFrom-Json
if ($missingState.resources[0]._exist -or $missingState.resources[0].scope -ne 'AllUsers') {
    throw 'A missing package must retain the requested scope in get output.'
}
$checked = @(& $ResourceScript -ResourceType psresourcelist -Operation test -stdinput $explicit)
if (($checked[0] | ConvertFrom-Json)._inDesiredState) {
    throw 'An AllUsers installation does not satisfy CurrentUser.'
}
$preview = @(& $ResourceScript -ResourceType psresourcelist -Operation set -WhatIf -stdinput $both)
$projected = ($preview[0] | ConvertFrom-Json).resources
if ($global:RemovalCalls.Count -or $projected[0].scope -ne 'AllUsers' -or
    !$projected[0]._metadata.whatIf -or $projected[1]._metadata.whatIf) {
    throw 'What-if must project a removal only in AllUsers.'
}
$null = & $ResourceScript -ResourceType psresourcelist -Operation set -stdinput $both
if (($global:RemovalCalls -join ',') -ne 'Sample:AllUsers') {
    throw 'Set must remove only the matching installed resource.'
}
$null = & $ResourceScript -ResourceType psresourcelist -Operation set -stdinput $omitted
if ($global:InstallCalls.Count) {
    throw 'An installation in any scope satisfies an omitted scope.'
}
$install = '{"repositoryName":"Fixture","resources":[{"name":"Other","version":"1.0.0","scope":"CurrentUser"},{"name":"Other","version":"1.0.0","scope":"AllUsers"}]}'
$null = & $ResourceScript -ResourceType psresourcelist -Operation set -stdinput $install
if (($global:InstallCalls | Sort-Object) -join ',' -ne 'Other:AllUsers,Other:CurrentUser') {
    throw 'Set must install both requested scopes independently.'
}
'@
        $probeFile = Join-Path $TestDrive 'ScopeProbe.ps1'
        Set-Content -LiteralPath $probeFile -Value $probe
        & pwsh -NoProfile -NonInteractive -File $probeFile -ResourceScript $resourceScript
        $LASTEXITCODE | Should -Be 0
    }
}
