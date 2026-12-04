# Copyright (c) Microsoft Corporation.
# Licensed under the MIT License.

Import-Module "$psscriptroot\PSGetTestUtils.psm1" -Force

Describe "Read PSGetModuleInfo xml file" -tags 'CI' {

    BeforeAll {
        $fileToRead = Join-Path -Path $PSScriptRoot -ChildPath "PSGetModuleInfo.xml"
    }

    It "Verifies expected error with null path" {
        { [Microsoft.PowerShell.PSResourceGet.UtilClasses.TestHooks]::ReadPSGetResourceInfo($null) } | Should -Throw -ErrorId 'PSInvalidOperationException'
    }

    It "Verifies expected error with invalid file path" {
        { [Microsoft.PowerShell.PSResourceGet.UtilClasses.TestHooks]::ReadPSGetResourceInfo('nonePath') } | Should -Throw -ErrorId 'PSInvalidOperationException'
    }

    It "Verifies PSGetModuleInfo.xml file is read successfully" {
        $psGetInfo = [Microsoft.PowerShell.PSResourceGet.UtilClasses.TestHooks]::ReadPSGetResourceInfo($fileToRead)
        CheckForExpectedPSGetInfo $psGetInfo
    }
}

Describe "Write PSGetModuleInfo xml file" -tags 'CI' {

    BeforeAll {
        $fileToRead = Join-Path -Path $PSScriptRoot -ChildPath "PSGetModuleInfo.xml"
        $fileToWrite = Join-Path -Path $TestDrive -ChildPath "PSGetModuleInfo_Write.xml"
    }

    It "Verifies expected error with null path" {
        $psGetInfo = [Microsoft.PowerShell.PSResourceGet.UtilClasses.TestHooks]::ReadPSGetResourceInfo($fileToRead)
        { [Microsoft.PowerShell.PSResourceGet.UtilClasses.TestHooks]::WritePSGetResourceInfo($null, $psGetInfo) } | Should -Throw -ErrorId 'PSInvalidOperationException'
    }

    It "Verifies file write is successful" {
        $psGetInfo = [Microsoft.PowerShell.PSResourceGet.UtilClasses.TestHooks]::ReadPSGetResourceInfo($fileToRead)
        { [Microsoft.PowerShell.PSResourceGet.UtilClasses.TestHooks]::WritePSGetResourceInfo($fileToWrite, $psGetInfo) } | Should -Not -Throw
    }

    It "Verifies written file can be read successfully" {
        $newGetInfo = [Microsoft.PowerShell.PSResourceGet.UtilClasses.TestHooks]::ReadPSGetResourceInfo($fileToWrite)
        CheckForExpectedPSGetInfo $newGetInfo
    }
}

Describe 'Read repository tags from V2 responses' -Tags 'CI' {
    BeforeAll {
        $rawTags = 'Azure psscript Deploy PSFunction_Deploy PSCommand_Deploy PSCmdlet_Deploy PSDscResource_Example PSIncludes_Function PSEdition_Core VM'
        $entry = [xml] @"
<entry>
    <properties>
        <Id>Example</Id>
        <Version>1.0.0</Version>
        <IsPrerelease>false</IsPrerelease>
        <Tags>$rawTags</Tags>
    </properties>
</entry>
"@
    }

    It 'exposes user tags and retains the resource type and includes for PowerShell Gallery' {
        $gallery = [Microsoft.PowerShell.PSResourceGet.UtilClasses.PSRepositoryInfo]::new(
            'PSGallery', 'https://www.powershellgallery.com/api/v2', 50, $false, $null, 'None', 'V2', $true)
        $resource = $null
        $errorMessage = ''

        [Microsoft.PowerShell.PSResourceGet.UtilClasses.PSResourceInfo]::TryConvertFromXml(
            $entry.DocumentElement, [ref] $resource, $gallery, [ref] $errorMessage) | Should -BeTrue
        ($resource.Tags -join ' ') | Should -BeExactly 'Azure Deploy VM'
        $resource.Type | Should -Be 'Script'
        $resource.Includes.Command | Should -Contain 'Deploy'
        $resource.Includes.Cmdlet | Should -Contain 'Deploy'
        $resource.Includes.DscResource | Should -Contain 'Example'
    }

    It 'retains all tags for other V2 repositories' {
        $repository = [Microsoft.PowerShell.PSResourceGet.UtilClasses.PSRepositoryInfo]::new(
            'Example', 'https://example.com/api/v2', 50, $false, $null, 'None', 'V2', $true)
        $resource = $null
        $errorMessage = ''

        [Microsoft.PowerShell.PSResourceGet.UtilClasses.PSResourceInfo]::TryConvertFromXml(
            $entry.DocumentElement, [ref] $resource, $repository, [ref] $errorMessage) | Should -BeTrue
        ($resource.Tags -join ' ') | Should -BeExactly $rawTags
    }
}
