$moduleRoot = Split-Path $PSScriptRoot -Parent
. "$moduleRoot/private/Get-OlderVsVersions.ps1"
. "$moduleRoot/private/Get-PeclLibraryZip.ps1"

Describe 'PECL dependency selection' {
    It 'resolves <Library> to <Expected>' -TestCases @(
        @{
            Library = 'c-client-2'; Expected = 'c-client-2007f-1-vs16-x64.zip'
            Files = @('c-client-2007f-vs16-x64.zip', 'c-client-2007f-1-vs16-x64.zip', 'c-client-2007f-1-vs16-x86.zip')
        },
        @{
            Library = 'c-client'; Expected = 'c-client-2007f-1-vs16-x64.zip'
            Files = @('c-client-2007f-1-vc15-x64.zip', 'c-client-2007f-1-vs16-x64.zip')
        },
        @{
            Library = 'libfoo.bar-2'; Expected = 'libfoo.bar-2.4.0-vs18-x64.zip'
            Files = @('libfooXbar-2.9.0-vs18-x64.zip', 'libfoo.bar-2.4.0-vs18-x64.zip', 'libfoo.bar-3.0.0-vs18-x64.zip')
        },
        @{
            Library = 'libfoo'; Expected = 'libfoo-2.10.0-vs18-x64.zip'
            Files = @('libfoo-2.9.0-vs18-x64.zip', 'libfoo-2.10.0-vs18-x64.zip', 'libfoo-3.0.0-vs17-x64.zip')
        }
    ) {
        param($Library, $Expected, $Files)
        $series = [PSCustomObject]@{ Links = @($Files | ForEach-Object { [PSCustomObject]@{ HREF = $_ } }) }
        Get-PeclLibraryZip -Library $Library -PhpVersion '8.6' -VsVersion vs18 -Arch x64 -ExtensionSeries $series | Should -Be $Expected
    }

    It 'does not select an incompatible architecture or toolset' {
        $series = [PSCustomObject]@{ Links = @(
            [PSCustomObject]@{ HREF = 'c-client-2007f-vs18-x86.zip' },
            [PSCustomObject]@{ HREF = 'c-client-2007f-vc14-x64.zip' }
        ) }
        Get-PeclLibraryZip -Library 'c-client-2' -PhpVersion '8.6' -VsVersion vs18 -Arch x64 -ExtensionSeries $series | Should -BeNullOrEmpty
    }
}
