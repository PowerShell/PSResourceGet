# Copyright (c) Microsoft Corporation.
# Licensed under the MIT License.

$ProgressPreference = "SilentlyContinue"
$modPath = "$psscriptroot/../PSGetTestUtils.psm1"
Import-Module $modPath -Force -Verbose

Describe 'Test Get-InstalledPSResource for Module' -tags 'CI' {

    BeforeAll{
        $PSGalleryName = Get-PSGalleryName
        $testModuleName = "test_module"
        $testScriptName = "test_script"
        $TestEmptyDirectoryPath = [System.IO.Path]::Combine($env:TEMP,'EmptyDir')

        Get-NewPSResourceRepositoryFile

        Install-PSResource -Name $testModuleName -Repository $PSGalleryName -TrustRepository
        Install-PSResource -Name $testModuleName -Repository $PSGalleryName -TrustRepository -Version "1.0"
        Install-PSResource -Name $testModuleName -Repository $PSGalleryName -TrustRepository -Version "3.0"
        Install-PSResource -Name $testModuleName -Repository $PSGalleryName -TrustRepository -Version "5.0"
        Install-PSResource -Name $testScriptName -Repository $PSGalleryName -TrustRepository

        $null = New-Item -Path $TestEmptyDirectoryPath -ItemType 'Directory'
    }

    AfterAll {
        Uninstall-PSResource -Name $testModuleName -Version "*" -ErrorAction SilentlyContinue -SkipDependencyCheck
        Uninstall-PSResource -Name $testScriptName -Version "*" -ErrorAction SilentlyContinue -SkipDependencyCheck
        Get-RevertPSResourceRepositoryFile

        if (Test-Path -Path $TestEmptyDirectoryPath -PathType 'Container') {
            Remove-Item -Path $TestEmptyDirectoryPath -Recurse -Force
        }
    }

    It "Get resources without any parameter values" {
        $pkgs = Get-InstalledPSResource
        $pkgs.Count | Should -BeGreaterThan 1
    }

    It "Get specific module resource by name" {
        $pkg = Get-InstalledPSResource -Name $testModuleName
        $pkg.Name | Should -Contain $testModuleName
        $pkg.Type | Should -Contain "Module"
    }

    It "Get specific script resource by name" {
        $pkg = Get-InstalledPSResource -Name $testScriptName
        $pkg.Name | Should -Be $testScriptName
        $pkg.Type | Should -Contain "Script"
    }

    It "Get script resource when given path to the script file" {
        $installedScript = Get-InstalledPSResource -Name $testScriptName
        $scriptFilePath = Join-Path -Path $installedScript.InstalledLocation -ChildPath "$testScriptName.ps1"

        $pkg = Get-InstalledPSResource -Path $scriptFilePath -Name $testScriptName
        $pkg.Name | Should -Be $testScriptName
        $pkg.Type | Should -Contain "Script"
    }

    It "Get script resource when given path to the script directory" {
        $installedScript = Get-InstalledPSResource -Name $testScriptName

        $pkg = Get-InstalledPSResource -Path $installedScript.InstalledLocation -Name $testScriptName
        $pkg.Name | Should -Be $testScriptName
        $pkg.Type | Should -Contain "Script"
    }

    It "Filter script resource by version when given path to the script directory" {
        $installedScript = Get-InstalledPSResource -Name $testScriptName
        $installedVersion = $installedScript.Version.ToString()
        if ($installedScript.Prerelease) {
            $installedVersion = "$installedVersion-$($installedScript.Prerelease)"
        }

        $pkg = Get-InstalledPSResource -Path $installedScript.InstalledLocation -Name $testScriptName -Version $installedVersion
        $pkg.Name | Should -Be $testScriptName
        $pkg.Version | Should -Be $installedScript.Version

        $pkg = Get-InstalledPSResource -Path $installedScript.InstalledLocation -Name $testScriptName -Version "999.0.0" -ErrorAction SilentlyContinue
        $pkg | Should -BeNullOrEmpty
    }

    It "Get saved script resource when its metadata XML is next to the script file" {
        $installedScript = Get-InstalledPSResource -Name $testScriptName
        $savedScriptDirectory = Join-Path -Path $TestDrive -ChildPath "SavedScripts"
        $null = New-Item -Path $savedScriptDirectory -ItemType Directory -Force

        $scriptFilePath = Join-Path -Path $installedScript.InstalledLocation -ChildPath "$testScriptName.ps1"
        $scriptInfoFilePath = Join-Path -Path (Join-Path -Path $installedScript.InstalledLocation -ChildPath "InstalledScriptInfos") -ChildPath "$($testScriptName)_InstalledScriptInfo.xml"
        Copy-Item -Path $scriptFilePath -Destination (Join-Path -Path $savedScriptDirectory -ChildPath "$testScriptName.ps1")
        Copy-Item -Path $scriptInfoFilePath -Destination (Join-Path -Path $savedScriptDirectory -ChildPath "$($testScriptName)_InstalledScriptInfo.xml")

        $pkg = Get-InstalledPSResource -Path $savedScriptDirectory -Name $testScriptName
        $pkg.Name | Should -Be $testScriptName
        $pkg.Type | Should -Contain "Script"

        $savedScriptFilePath = Join-Path -Path $savedScriptDirectory -ChildPath "$testScriptName.ps1"
        $pkg = Get-InstalledPSResource -Path $savedScriptFilePath -Name $testScriptName
        $pkg.Name | Should -Be $testScriptName
        $pkg.Type | Should -Contain "Script"

        $installedVersion = $installedScript.Version.ToString()
        if ($installedScript.Prerelease) {
            $installedVersion = "$installedVersion-$($installedScript.Prerelease)"
        }

        $pkg = Get-InstalledPSResource -Path $savedScriptDirectory -Name $testScriptName -Version $installedVersion
        $pkg.Name | Should -Be $testScriptName
        $pkg.Version | Should -Be $installedScript.Version

        $pkg = Get-InstalledPSResource -Path $savedScriptDirectory -Name $testScriptName -Version "999.0.0" -ErrorAction SilentlyContinue
        $pkg | Should -BeNullOrEmpty
    }

    It "Prefers InstalledScriptInfos metadata over sibling metadata when both exist" {
        $installedScript = Get-InstalledPSResource -Name $testScriptName
        $precedenceDirectory = Join-Path -Path $TestDrive -ChildPath "SavedScriptsWithBothMetadata"
        $installedScriptInfosDirectory = Join-Path -Path $precedenceDirectory -ChildPath "InstalledScriptInfos"
        $null = New-Item -Path $installedScriptInfosDirectory -ItemType Directory -Force

        $scriptInfoFileName = "$($testScriptName)_InstalledScriptInfo.xml"
        $scriptFilePath = Join-Path -Path $installedScript.InstalledLocation -ChildPath "$testScriptName.ps1"
        $scriptInfoFilePath = Join-Path -Path (Join-Path -Path $installedScript.InstalledLocation -ChildPath "InstalledScriptInfos") -ChildPath $scriptInfoFileName

        Copy-Item -Path $scriptFilePath -Destination (Join-Path -Path $precedenceDirectory -ChildPath "$testScriptName.ps1")
        Copy-Item -Path $scriptInfoFilePath -Destination (Join-Path -Path $installedScriptInfosDirectory -ChildPath $scriptInfoFileName)

        $siblingScriptInfoFilePath = Join-Path -Path $precedenceDirectory -ChildPath $scriptInfoFileName
        [xml]$siblingScriptInfoXml = Get-Content -Path $scriptInfoFilePath -Raw
        foreach ($node in $siblingScriptInfoXml.SelectNodes("//*[local-name()='S' and (@N='Version' or @N='NormalizedVersion')]")) {
            $node.InnerText = "999.0.0"
        }
        $siblingScriptInfoXml.Save($siblingScriptInfoFilePath)

        $installedVersion = $installedScript.Version.ToString()
        if ($installedScript.Prerelease) {
            $installedVersion = "$installedVersion-$($installedScript.Prerelease)"
        }

        $pkg = Get-InstalledPSResource -Path $precedenceDirectory -Name $testScriptName -Version $installedVersion
        $pkg.Name | Should -Be $testScriptName
        $pkg.Version | Should -Be $installedScript.Version

        $pkg = Get-InstalledPSResource -Path $precedenceDirectory -Name $testScriptName -Version "999.0.0" -ErrorAction SilentlyContinue
        $pkg | Should -BeNullOrEmpty
    }

    It "Get module resource when given path to the directory containing the module directory" {
        $installedModule = Get-InstalledPSResource -Name $testModuleName -Version "1.0.0.0"
        $containingDirectory = $installedModule.InstalledLocation

        $pkg = Get-InstalledPSResource -Path $containingDirectory -Name $testModuleName -Version "1.0.0.0"
        $pkg.Name | Should -Contain $testModuleName
        $pkg.Version | Should -Be "1.0.0.0"
        $pkg.Type | Should -Contain "Module"
    }

    It "Get resource when given Name to <Reason> <Version>" -TestCases @(
        @{Name="*est_modul*";    ExpectedName=$testModuleName; Reason="validate name, with wildcard at beginning and end of name: *est_modul*"},
        @{Name="test_mod*";      ExpectedName=$testModuleName; Reason="validate name, with wildcard at end of name: test_mod*"},
        @{Name="*est_module";    ExpectedName=$testModuleName; Reason="validate name, with wildcard at beginning of name: *est_module"},
        @{Name="tes*ule";        ExpectedName=$testModuleName; Reason="validate name, with wildcard in middle of name: tes*ule"}
    ) {
        param($Version, $ExpectedVersion)
        $pkgs = Get-InstalledPSResource -Name $Name
        $pkgs.Name | Should -Contain $testModuleName
    }

    $testCases = [array](
        @{Version="[1.0.0.0]";          ExpectedVersion="1.0.0.0";                           Reason="validate version, exact match"},
        @{Version="1.0.0.0";            ExpectedVersion="1.0.0.0";                           Reason="validate version, exact match without bracket syntax"},
        @{Version="[1.0.0.0, 5.0.0.0]"; ExpectedVersion=@("5.0.0.0", "3.0.0.0", "1.0.0.0");  Reason="validate version, exact range inclusive"},
        @{Version="(1.0.0.0, 5.0.0.0)"; ExpectedVersion=@("3.0.0.0");                        Reason="validate version, exact range exclusive"},
        @{Version="(1.0.0.0,)";         ExpectedVersion=@("5.0.0.0", "3.0.0.0");             Reason="validate version, minimum version exclusive"},
        @{Version="[1.0.0.0,)";         ExpectedVersion=@("5.0.0.0", "3.0.0.0", "1.0.0.0");  Reason="validate version, minimum version inclusive"},
        @{Version="(,5.0.0.0)";         ExpectedVersion=@("3.0.0.0", "1.0.0.0");             Reason="validate version, maximum version exclusive"},
        @{Version="(,5.0.0.0]";         ExpectedVersion=@("5.0.0.0", "3.0.0.0", "1.0.0.0");  Reason="validate version, maximum version inclusive"},
        @{Version="[1.0.0.0, 5.0.0.0)"; ExpectedVersion=@("3.0.0.0", "1.0.0.0");             Reason="validate version, mixed inclusive minimum and exclusive maximum version"}
    )

    It "Get resource when given Name to <Reason> <Version>" -TestCases $testCases {
        param($Version, $ExpectedVersion)
        $pkgs = Get-InstalledPSResource -Name $testModuleName -Version $Version
        $pkgs.Name | Should -Contain $testModuleName
        $pkgs.Version | Should -Be $ExpectedVersion
    }

    It "Throw invalid version error when passing incorrectly formatted version such as <Description>" -TestCases @(
        @{Version='[1.*.0]';         Description="version with wildcard in middle"},
        @{Version='[*.0.0.0]';       Description="version with wildcard at start"},
        @{Version='[1.*.0.0]';       Description="version with wildcard at second digit"},
        @{Version='[1.0.*.0]';       Description="version with wildcard at third digit"},
        @{Version='[1.0.0.*';        Description="version with wildcard at end"},
        @{Version='[1..0.0]';        Description="version with missing digit in middle"},
        @{Version='[1.0.0.]';        Description="version with missing digit at end"},
        @{Version='[1.0.0.0.0]';     Description="version with more than 4 digits"}
    ) {
        param($Version, $Description)

        $res = $null
        try {
            $res = Find-PSResource -Name $testModuleName -Version $Version -Repository $PSGalleryName -ErrorAction Ignore
        }
        catch {}

        $res | Should -BeNullOrEmpty
    }

    # These versions technically parse into proper NuGet versions, but will not return the version expected
    It "Does not return resource when passing incorrectly formatted version such as <Description>, does not throw error" -TestCases @(
        @{Version='(1.0.0.0)';       Description="exclusive version (8.1.0.0)"},
        @{Version='[1-0-0-0]';       Description="version formatted with invalid delimiter"}

    ) {
        param($Version, $Description)

        $res = $null
        try {
            $res = Find-PSResource -Name $testModuleName -Version $Version -Repository $PSGalleryName -ErrorAction Ignore
        }
        catch {}

        $res | Should -BeNullOrEmpty
    }

    It "Get resources when given Name, and Version is '*'" {
        $pkgs = Get-InstalledPSResource -Name $testModuleName -Version "*"
        $pkgs.Count | Should -BeGreaterOrEqual 2
    }

    It "Get prerelease version module when version with correct prerelease label is specified" {
        Install-PSResource -Name $testModuleName -Version "5.2.5-alpha001" -Repository $PSGalleryName -TrustRepository
        $res = Get-InstalledPSResource -Name $testModuleName -Version "5.2.5" -ErrorAction SilentlyContinue
        $res | Should -BeNullOrEmpty
        $res = Get-InstalledPSResource -Name $testModuleName -Version "5.2.5-alpha001"
        $res.Name | Should -Be $testModuleName
        $res.Version | Should -Be "5.2.5"
        $res.Prerelease | Should -Be "alpha001"
    }

    It "Get prerelease version script when version with correct prerelease label is specified" {
        Install-PSResource -Name $testScriptName -Version "3.0.0-alpha" -Repository $PSGalleryName -TrustRepository
        $res = Get-InstalledPSResource -Name $testScriptName -Version "3.0.0" -ErrorAction SilentlyContinue
        $res | Should -BeNullOrEmpty
        $res = Get-InstalledPSResource -Name $testScriptName -Version "3.0.0-alpha"
        $res.Name | Should -Be $testScriptName
        $res.Version | Should -Be "3.0.0"
        $res.Prerelease | Should -Be "alpha"
    }

    It "Throw package not found error when searching for module that does not exist" {
        Get-InstalledPSResource -Name "DoesNotExist" -ErrorVariable err -ErrorAction SilentlyContinue
        $err[0].FullyQualifiedErrorId | Should -BeExactly "InstalledPackageNotFound,Microsoft.PowerShell.PSResourceGet.Cmdlets.GetInstalledPSResourceCommand"
    }

    It "Get definition for alias 'Get-PSResource'" {
        (Get-Alias Get-PSResource).Definition | Should -BeExactly 'Get-InstalledPSResource'
    }

    It "Get definition for alias 'gres'" {
        (Get-Alias gres).Definition | Should -BeExactly 'Get-InstalledPSResource'
    }

    It "Should not throw on ErrorAction ignore when no subdirectories are found" {
        { Get-InstalledPSResource -Path $TestEmptyDirectoryPath -ErrorAction 'Ignore' } | Should -Not -Throw
    }

    # Windows only
    It "Get resource under CurrentUser scope - Windows only" -Skip:(!(Get-IsWindows)) {
        $pkg = Get-InstalledPSResource -Name $testModuleName -Scope CurrentUser
        $pkg[0].Name | Should -Be $testModuleName
        $pkg[0].InstalledLocation.ToString().Contains("Documents") | Should -Be $true
    }

    # Windows only
    It "Get resource under AllUsers scope when module is installed under CurrentUser - Windows only" -Skip:(!(Get-IsWindows)) {
        $pkg = Get-InstalledPSResource -Name $testModuleName -Scope AllUsers
        $pkg | Should -BeNullOrEmpty
    }

    # Windows only
    It "Get resource under AllUsers scope - Windows only" -Skip:(!((Get-IsWindows) -and (Test-IsAdmin))) {
        Install-PSResource -Name $testModuleName -Repository $PSGalleryName -TrustRepository -Scope AllUsers
        $pkg = Get-InstalledPSResource -Name $testModuleName -Scope AllUsers
        $pkg.Name | Should -Be $testModuleName
        $pkg.InstalledLocation.ToString().Contains("Program Files") | Should -Be $true
    }

    # Windows only
    It "Get resource under CurrentUser scope when module is installed under AllUsers - Windows only" -Skip:(!((Get-IsWindows) -and (Test-IsAdmin))) {
        Uninstall-PSResource -Name $testModuleName -Version "*" -SkipDependencyCheck
        Install-PSResource -Name $testModuleName -Repository $PSGalleryName -TrustRepository -Scope AllUsers
        $pkg = Get-InstalledPSResource -Name $testModuleName -Scope CurrentUser
        $pkg | Should -BeNullOrEmpty
    }

    # Unix only
    # Expected path should be similar to: '/home/janelane/.local/share/powershell/Modules'
    It "Get resource under CurrentUser scope - Unix only" -Skip:(Get-IsWindows) {
        Install-PSResource -Name "testmodule99" -Repository $PSGalleryName -TrustRepository -Scope CurrentUser
        $pkg = Get-InstalledPSResource "testmodule99" -Scope CurrentUser
        $pkg.Name | Should -contain "testmodule99"
        $pkg.InstalledLocation.ToString().Contains("/.local") | Should -Be $true
    }
}
