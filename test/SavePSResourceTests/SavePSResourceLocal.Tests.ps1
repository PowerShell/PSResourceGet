# Copyright (c) Microsoft Corporation.
# Licensed under the MIT License.

$ProgressPreference = "SilentlyContinue"
$modPath = "$psscriptroot/../PSGetTestUtils.psm1"
Import-Module $modPath -Force -Verbose

Describe 'Test Save-PSResource for local repositories' -tags 'CI' {

    BeforeAll {
        $localRepo = "psgettestlocal"
		$localUNCRepo = "psgettestlocal3"
        $moduleName = "test_local_mod"
        $moduleName2 = "test_local_mod2"
        $moduleName3 = "testModule99"
        Get-NewPSResourceRepositoryFile
        Register-LocalRepos

        Get-ModuleResourcePublishedToLocalRepoTestDrive $moduleName $localRepo "1.0.0"
        Get-ModuleResourcePublishedToLocalRepoTestDrive $moduleName $localRepo "3.0.0"
        Get-ModuleResourcePublishedToLocalRepoTestDrive $moduleName $localRepo "5.0.0"
        Get-ModuleResourcePublishedToLocalRepoTestDrive $moduleName2 $localRepo "5.0.0"


        $SaveDir = Join-Path $TestDrive 'SavedResources'
        $saveItem = New-Item -Item Directory $SaveDir -Force
		$SaveDirUNC = $saveItem.FullName -Replace '^(.):', '\\localhost\$1$'
    }

    AfterEach {
        # Delete contents of save directory
        Remove-Item -Path (Join-Path $SaveDir '*') -Recurse -Force -ErrorAction SilentlyContinue
    }

    AfterAll {
        Get-RevertPSResourceRepositoryFile
    }

    It "Save specific module resource by name" {
        Save-PSResource -Name $moduleName -Repository $localRepo -Path $SaveDir -TrustRepository
        $pkgDir = Get-ChildItem -Path $SaveDir | Where-Object Name -eq $moduleName
        $pkgDir | Should -Not -BeNullOrEmpty
        (Get-ChildItem $pkgDir.FullName) | Should -HaveCount 1
    }

	It "Save specific module resource by name from UNC repository" {
        Save-PSResource -Name $moduleName -Repository $localUNCRepo -Path $SaveDir -TrustRepository
        $pkgDir = Get-ChildItem -Path $SaveDir | Where-Object Name -eq $moduleName
        $pkgDir | Should -Not -BeNullOrEmpty
        (Get-ChildItem $pkgDir.FullName) | Should -HaveCount 1
    }

	It "Save specific module resource by name to a UNC path" {
        Save-PSResource -Name $moduleName -Repository $localRepo -Path $SaveDirUNC -TrustRepository
        $pkgDir = Get-ChildItem -Path $SaveDirUNC | Where-Object Name -eq $moduleName
        $pkgDir | Should -Not -BeNullOrEmpty
        (Get-ChildItem $pkgDir.FullName) | Should -HaveCount 1
    }

	It "Save specific module resource by name from UNC repository to a UNC path" {
        Save-PSResource -Name $moduleName -Repository $localUNCRepo -Path $SaveDirUNC -TrustRepository
        $pkgDir = Get-ChildItem -Path $SaveDirUNC | Where-Object Name -eq $moduleName
        $pkgDir | Should -Not -BeNullOrEmpty
        (Get-ChildItem $pkgDir.FullName) | Should -HaveCount 1
    }

    It "Should save resource given no -Path parameter" {
        Push-Location $SaveDir
        Save-PSResource -Name $moduleName -Repository $localRepo -TrustRepository
        $pkgDir = Get-ChildItem $SaveDir | Where-Object Name -eq $moduleName
        $pkgDir | Should -Not -BeNullOrEmpty
        $pkgDirVersion = Get-ChildItem -Path $pkgDir.FullName
        $pkgDirVersion.Name | Should -Be "5.0.0"
        Pop-Location
    }

    It "Save multiple resources by name" {
        $pkgNames = @($moduleName, $moduleName2)
        Save-PSResource -Name $pkgNames -Repository $localRepo -Path $SaveDir -TrustRepository
        $pkgDirs = Get-ChildItem -Path $SaveDir | Where-Object { $_.Name -eq $moduleName -or $_.Name -eq $moduleName2 }
        $pkgDirs | Should -HaveCount 2
        (Get-ChildItem $pkgDirs[0].FullName) | Should -HaveCount 1
        (Get-ChildItem $pkgDirs[1].FullName) | Should -HaveCount 1
    }

    It "Should not save resource given nonexistent name" {
        Save-PSResource -Name NonExistentModule -Repository $localRepo -Path $SaveDir -ErrorVariable err -ErrorAction SilentlyContinue -TrustRepository
        $pkgDir = Get-ChildItem -Path $SaveDir | Where-Object Name -eq "NonExistentModule"
        $pkgDir.Name | Should -BeNullOrEmpty
    }

    It "Should save resource given name and exact version" {
        Save-PSResource -Name $moduleName -Version "1.0.0" -Repository $localRepo -Path $SaveDir -TrustRepository
        $pkgDir = Get-ChildItem -Path $SaveDir | Where-Object Name -eq $moduleName
        $pkgDir | Should -Not -BeNullOrEmpty
        $pkgDirVersion = Get-ChildItem $pkgDir.FullName
        $pkgDirVersion.Name | Should -Be "1.0.0"
    }

    It "Should save resource given name and version '3.*'" {
        Save-PSResource -Name $moduleName -Version "3.*" -Repository $localRepo -Path $SaveDir -TrustRepository
        $pkgDir = Get-ChildItem -Path $SaveDir | Where-Object Name -eq $moduleName
        $pkgDir | Should -Not -BeNullOrEmpty
        $pkgDirVersion = Get-ChildItem -Path $pkgDir.FullName
        $pkgDirVersion.Name | Should -Be "3.0.0"
    }

    It "Should save resource given name and exact version with bracket syntax" {
        Save-PSResource -Name $moduleName -Version "[1.0.0]" -Repository $localRepo -Path $SaveDir -TrustRepository
        $pkgDir = Get-ChildItem -Path $SaveDir | Where-Object Name -eq $moduleName
        $pkgDir | Should -Not -BeNullOrEmpty
        $pkgDirVersion = Get-ChildItem -Path $pkgDir.FullName
        $pkgDirVersion.Name | Should -Be "1.0.0"
    }

   It "Should save resource given name and exact range inclusive [1.0.0, 3.0.0]" {
       Save-PSResource -Name $moduleName -Version "[1.0.0, 3.0.0]" -Repository $localRepo -Path $SaveDir -TrustRepository
       $pkgDir = Get-ChildItem -Path $SaveDir | Where-Object Name -eq $moduleName
       $pkgDir | Should -Not -BeNullOrEmpty
       $pkgDirVersion = Get-ChildItem -Path $pkgDir.FullName
       $pkgDirVersion.Name | Should -Be "3.0.0"
   }

    It "Should save resource given name and exact range exclusive (1.0.0, 5.0.0)" {
        Save-PSResource -Name $moduleName -Version "(1.0.0, 5.0.0)" -Repository $localRepo -Path $SaveDir -TrustRepository
        $pkgDir = Get-ChildItem -Path $SaveDir | Where-Object Name -eq $moduleName
        $pkgDir | Should -Not -BeNullOrEmpty
        $pkgDirVersion = Get-ChildItem -Path $pkgDir.FullName
        $pkgDirVersion.Name | Should -Be "3.0.0"
    }

    It "Should not save resource with incorrectly formatted version such as exclusive version (1.0.0.0)" {
        $Version="(1.0.0.0)"
        try {
            Save-PSResource -Name $moduleName -Version $Version -Repository $localRepo -Path $SaveDir -ErrorAction SilentlyContinue -TrustRepository
        }
        catch
        {}

        $pkgDir = Get-ChildItem -Path $SaveDir | Where-Object Name -eq $moduleName
        $pkgDir | Should -BeNullOrEmpty
        $Error.Count | Should -BeGreaterThan 0
        $Error[0].FullyQualifiedErrorId  | Should -Be "IncorrectVersionFormat,Microsoft.PowerShell.PSResourceGet.Cmdlets.SavePSResource"
    }

    It "Save PSResourceInfo object piped in for prerelease version object" {
        Find-PSResource -Name $moduleName -Version "5.0.0" -Repository $localRepo | Save-PSResource -Path $SaveDir -TrustRepository
        $pkgDir = Get-ChildItem -Path $SaveDir | Where-Object Name -eq $moduleName
        $pkgDir | Should -Not -BeNullOrEmpty
        (Get-ChildItem -Path $pkgDir.FullName) | Should -HaveCount 1
    }

    # Regression test for https://github.com/PowerShell/PSResourceGet/issues/1819
    It "Save module that contains empty files" {
        $emptyFilesModule = "test_empty_files_mod"
        $moduleBase = Join-Path $TestDrive $emptyFilesModule
        $null = New-Item -Path (Join-Path $moduleBase "internal") -ItemType Directory -Force
        New-ModuleManifest -Path (Join-Path $moduleBase "$emptyFilesModule.psd1") -ModuleVersion "1.0.0" -Description "Module with empty files"
        $null = New-Item -Path (Join-Path $moduleBase "empty.txt") -ItemType File
        $null = New-Item -Path (Join-Path $moduleBase "internal" "placeholder.txt") -ItemType File
        Publish-PSResource -Path $moduleBase -Repository $localRepo

        # The empty files must be in the .nupkg, otherwise this test would not be exercising extraction
        $nupkgPath = Join-Path $TestDrive "testdir" "$emptyFilesModule.1.0.0.nupkg"
        $archive = [System.IO.Compression.ZipFile]::OpenRead($nupkgPath)
        try {
            $emptyEntries = ($archive.Entries | Where-Object Length -eq 0).FullName
        }
        finally {
            $archive.Dispose()
        }
        $emptyEntries | Should -Contain "empty.txt"
        $emptyEntries | Should -Contain "internal/placeholder.txt"

        Save-PSResource -Name $emptyFilesModule -Repository $localRepo -Path $SaveDir -TrustRepository

        $versionDir = Join-Path $SaveDir $emptyFilesModule "1.0.0"
        Join-Path $versionDir "$emptyFilesModule.psd1" | Should -Exist
        foreach ($emptyFile in "empty.txt", "internal/placeholder.txt") {
            $savedFile = Join-Path $versionDir $emptyFile
            $savedFile | Should -Exist
            (Get-Item $savedFile).Length | Should -Be 0
        }
    }

    It "Save module as a nupkg" {
        Save-PSResource -Name $moduleName -Version "1.0.0" -Repository $localRepo -Path $SaveDir -AsNupkg -TrustRepository
        $pkgDir = Get-ChildItem -Path $SaveDir | Where-Object Name -eq "$moduleName.1.0.0.nupkg"
        $pkgDir | Should -Not -BeNullOrEmpty
    }

    It "Save module, should search through all repositories and only install from the first repo containing the package" {
        Save-PSResource -Name $moduleName3 -Version "0.0.93" -Path $SaveDir -TrustRepository -ErrorVariable ev -ErrorAction SilentlyContinue
        $ev | Should -HaveCount 1 ## This comes from MAR not having the module so the error is thrown from that repository before falling back to the next repository
        $pkgDir = Get-ChildItem -Path $SaveDir | Where-Object Name -eq "$moduleName3"
        $pkgDir | Should -Not -BeNullOrEmpty
    }

    It "Save module and include XML metadata file" {
        Save-PSResource -Name $moduleName -Version "1.0.0" -Repository $localRepo -Path $SaveDir -IncludeXml -TrustRepository
        $pkgDir = Get-ChildItem -Path $SaveDir | Where-Object Name -eq $moduleName
        $pkgDir | Should -Not -BeNullOrEmpty
        $pkgDirVersion = Get-ChildItem -Path $pkgDir.FullName
        $pkgDirVersion.Name | Should -Be "1.0.0"
        $xmlFile = Get-ChildItem -Path $pkgDirVersion.FullName | Where-Object Name -eq "PSGetModuleInfo.xml"
        $xmlFile | Should -Not -BeNullOrEmpty
    }

    It "Save module using -PassThru" {
        $res = Save-PSResource -Name $moduleName -Version "1.0.0" -Repository $localRepo -Path $SaveDir -PassThru -TrustRepository
        $res.Name | Should -Be $moduleName
        $res.Version | Should -Be "1.0.0"
    }

    It "Save module via InputObject by piping from Find-PSResource" {
        $modules = Find-PSResource -Name "*" -Repository $localRepo
        $modules.Count | Should -BeGreaterThan 1

        Save-PSResource -Path $SaveDir -TrustRepository -InputObject $modules

        $pkgDir = Get-ChildItem -Path $SaveDir
        $pkgDir | Should -Not -BeNullOrEmpty
        $pkgDir.Count | Should -BeGreaterThan 1
    }

    # Save module that is not authenticode signed
    # Should FAIL to save the module
    It "Save module that is not authenticode signed" -Skip:(!(Get-IsWindows)) {
        $res = Save-PSResource -Name $moduleName -Version "5.0.0" -AuthenticodeCheck -Repository $localRepo -TrustRepository -Path $SaveDir -ErrorAction SilentlyContinue -ErrorVariable err -PassThru
        $res | Should -BeNullOrEmpty
        $err.Count | Should -Not -BeNullOrEmpty
        $err[0].FullyQualifiedErrorId | Should -Contain "GetAuthenticodeSignatureError,Microsoft.PowerShell.PSResourceGet.Cmdlets.SavePSResource"
        $err[1].FullyQualifiedErrorId | Should -Contain "InstallPackageFailure,Microsoft.PowerShell.PSResourceGet.Cmdlets.SavePSResource"
    }

    It "Save module using -Quiet" {
        $res = Save-PSResource -Name $moduleName -Version "1.0.0" -Repository $localRepo -Path $SaveDir -PassThru -TrustRepository -Quiet
        $res.Name | Should -Be $moduleName
        $res.Version | Should -Be "1.0.0"
    }

    It "Get definition for alias 'svres'" {
        (Get-Alias svres).Definition | Should -BeExactly 'Save-PSResource'
    }
}
