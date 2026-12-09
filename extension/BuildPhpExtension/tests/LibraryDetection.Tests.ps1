Describe 'RabbitMQ OpenSSL dependency selection' {
    BeforeAll {
        $moduleRoot = Split-Path $PSScriptRoot -Parent
        . "$moduleRoot/private/Get-File.ps1"
        . "$moduleRoot/private/Get-LibrariesFromConfig.ps1"
        . "$moduleRoot/private/Get-OlderVsVersions.ps1"
        . "$moduleRoot/private/Get-PeclLibraryZip.ps1"
    }

    It 'selects <Expected> for PHP <PhpVersion> <Arch> when <FirstLibrary> appears first' -TestCases @(
        foreach ($arch in @('x64', 'x86')) {
            foreach ($phpVersion in @('7.4', '8.0', '8.1', '8.1.31', '8.2', '8.2.30', '8.3', '8.4', '8.5', '8.6', '8.7')) {
                foreach ($firstLibrary in @('librabbitmq', 'librabbitmq.openssl1.1', 'librabbitmq.openssl3')) {
                    @{
                        PhpVersion = $phpVersion
                        Arch = $arch
                        VsVersion = switch ($phpVersion) { '7.4' { 'vc15' } { $_ -in @('8.4', '8.5') } { 'vs17' } { $_ -in @('8.6', '8.7') } { 'vs18' } default { 'vs16' } }
                        FirstLibrary = $firstLibrary
                        Expected = if ($phpVersion -in @('8.0', '8.1', '8.1.31')) { 'librabbitmq.openssl1.1' } else { 'librabbitmq' }
                    }
                }
            }
        }
    ) {
        param($PhpVersion, $Arch, $VsVersion, $FirstLibrary, $Expected)

        $packages = [ordered]@{}
        @($FirstLibrary, 'librabbitmq', 'librabbitmq.openssl1.1', 'librabbitmq.openssl3') | Select-Object -Unique | ForEach-Object {
            $version = if ($_ -eq 'librabbitmq') { '0.18.1' } else { '0.15.0' }
            $packages["$_-$version-$VsVersion-$Arch.zip"] = @('librabbitmq.4.lib', 'rabbitmq.4.lib')
        }
        $mapping = @{ $VsVersion = @{ $Arch = $packages } } | ConvertTo-Json -Depth 5
        Mock Get-File {
            param($Url)
            if ($Url -like '*/libmapping.json') {
                return [PSCustomObject]@{ Content = $mapping }
            }
            return [PSCustomObject]@{ Content = '<html></html>' }
        }

        $libraries = @(Get-LibrariesFromConfig -PhpVersion $PhpVersion -Extension amqp -VsVersion $VsVersion -Arch $Arch -ConfigW32Content 'CHECK_LIB("rabbitmq.4.lib", "amqp")')
        $libraries.Count | Should -Be 1
        $libraries[0] | Should -Be "$Expected-0"

        $series = [PSCustomObject]@{ Links = @($packages.Keys | ForEach-Object { [PSCustomObject]@{ HREF = $_ } }) }
        $expectedVersion = if ($Expected -eq 'librabbitmq') { '0.18.1' } else { '0.15.0' }
        Get-PeclLibraryZip -Library $libraries[0] -PhpVersion $PhpVersion -VsVersion $VsVersion -Arch $Arch -ExtensionSeries $series | Should -Be "$Expected-$expectedVersion-$VsVersion-$Arch.zip"
    }
}

Describe 'librdkafka OpenSSL dependency selection' {
    BeforeAll {
        $moduleRoot = Split-Path $PSScriptRoot -Parent
        . "$moduleRoot/private/Get-File.ps1"
        . "$moduleRoot/private/Get-LibrariesFromConfig.ps1"
        . "$moduleRoot/private/Get-OlderVsVersions.ps1"
        . "$moduleRoot/private/Get-PeclLibraryZip.ps1"
    }

    It 'selects <ExpectedVersion> for PHP <PhpVersion> <Arch> with <FirstVersion> first in the catalog' -TestCases @(
        foreach ($arch in @('x64', 'x86')) {
            foreach ($phpVersion in @('8.0', '8.0.30', '8.1', '8.1.34', '8.2', '8.3', '8.4', '8.5', '8.6')) {
                foreach ($firstVersion in @('1.6.2', '2.16.0')) {
                    @{
                        PhpVersion = $phpVersion
                        Arch = $arch
                        VsVersion = switch ($phpVersion) { { $_ -in @('8.4', '8.5') } { 'vs17' } '8.6' { 'vs18' } default { 'vs16' } }
                        FirstVersion = $firstVersion
                        ExpectedVersion = if ($phpVersion -in @('8.0', '8.0.30', '8.1', '8.1.34')) { '1.6.2' } else { '2.16.0' }
                    }
                }
            }
        }
    ) {
        param($PhpVersion, $Arch, $VsVersion, $FirstVersion, $ExpectedVersion)

        $packages = [ordered]@{}
        @($FirstVersion, '1.5.3', '1.6.2', '2.16.0') | Select-Object -Unique | ForEach-Object {
            $packages["librdkafka-$_-$VsVersion-$Arch.zip"] = @('librdkafka.lib')
        }
        $mapping = @{ $VsVersion = @{ $Arch = $packages } } | ConvertTo-Json -Depth 5
        Mock Get-File {
            param($Url)
            if ($Url -like '*/libmapping.json') {
                return [PSCustomObject]@{ Content = $mapping }
            }
            return [PSCustomObject]@{ Content = '<html></html>' }
        }

        $libraries = @(Get-LibrariesFromConfig -PhpVersion $PhpVersion -Extension rdkafka -VsVersion $VsVersion -Arch $Arch -ConfigW32Content 'CHECK_LIB("librdkafka.lib", "rdkafka")')
        $libraries.Count | Should -Be 1
        $libraries[0] | Should -Be $(if ($ExpectedVersion -eq '1.6.2') { 'librdkafka-1' } else { 'librdkafka' })
        $series = [PSCustomObject]@{ Links = @($packages.Keys | ForEach-Object { [PSCustomObject]@{ HREF = $_ } }) }
        Get-PeclLibraryZip -Library $libraries[0] -PhpVersion $PhpVersion -VsVersion $VsVersion -Arch $Arch -ExtensionSeries $series | Should -Be "librdkafka-$ExpectedVersion-$VsVersion-$Arch.zip"
    }
}
