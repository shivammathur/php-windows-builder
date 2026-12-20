<?php

use Composer\Semver\Semver;

require 'phar://' . __DIR__ . '/semver/semver.phar/vendor/autoload.php';
require __DIR__ . '/package-lists.php';

// Composer/PIE library names that differ from the Windows archive names.
function libraryPackages(string $name): array
{
    $aliases = [
        'enchant-2' => ['libenchant2'],
        'freetype2' => ['freetype'],
        'jpeg' => ['libjpeg', 'libjpeg-turbo'],
        'libxml' => ['libxml2'],
        'snmp' => ['net-snmp'],
    ];
    return $aliases[$name] ?? [$name, 'lib' . $name];
}

function libraryVersion(array $packages, string $name, string $php, array $toolsets, bool $pecl): ?string
{
    // Add-Boost installs a separate source archive outside the PECL feed.
    if ($pecl && $name === 'boost') {
        return null;
    }
    // Match the OpenSSL 1.1 variants selected by Get-LibrariesFromConfig.
    $legacy = $pecl && ($php === '8.0' || $php === '8.1');
    foreach ($toolsets as $vs) {
        foreach (libraryPackages($name) as $package) {
            if ($legacy && $package === 'librabbitmq') {
                $package = 'librabbitmq.openssl1.1';
            }
            $versions = $packages[$vs][$package] ?? [];
            if ($legacy && $package === 'librdkafka') {
                $versions = preg_grep('/^1\./', $versions);
            }
            if ($versions) {
                usort($versions, 'version_compare');
                return end($versions);
            }
        }
    }
    return null;
}

if (!function_exists('curl_multi_init')) {
    fwrite(STDERR, "PHP cURL is unavailable. Keeping unverified targets.\n");
    exit;
}

$requirements = json_decode($argv[1], true, 512, JSON_THROW_ON_ERROR);
$config = json_decode(file_get_contents($argv[2]), true, 512, JSON_THROW_ON_ERROR);
$toolsets = $config['php'];
$compatible = [];
// Get-PeclLibraryZip checks the current toolset, then older ones down to VC15.
foreach (array_unique($toolsets) as $vs) {
    $compatible[$vs] = array_filter(array_keys($config['vs']), function ($candidate) use ($vs) {
        return $candidate === $vs || ($candidate >= 'vc15' && $candidate < $vs);
    });
    rsort($compatible[$vs]);
}
$pending = [];
foreach (explode(',', $argv[3]) as $php) {
    if (!isset($toolsets[$php])) {
        continue;
    }
    foreach (array_intersect(array_slice($argv, 4), ['x64', 'x86']) as $arch) {
        $pending["$php-$arch"] = $requirements;
    }
}

// Follow the builder's search order. Only fetch fallback indexes for libraries
// missing from a successfully downloaded list. Share each index across targets.
$excluded = [];
foreach (['stable', 'sdk', 'pecl', 'archives'] as $source) {
    if (!$pending) {
        break;
    }
    $paths = [];
    foreach ($pending as $target => $libraries) {
        [$php, $arch] = explode('-', $target);
        $vs = $toolsets[$php];
        $paths[$target] = [
            'stable' => "php-sdk/deps/series/packages-$php-$vs-$arch-stable.txt",
            'sdk' => "php-sdk/deps/$vs/$arch/",
            'pecl' => 'pecl/deps/packages.txt',
            'archives' => 'pecl/deps/archives/',
        ][$source];
    }

    $lists = downloadPackageLists($paths);
    $pecl = $source === 'pecl' || $source === 'archives';
    foreach ($pending as $target => $libraries) {
        [$php, $arch] = explode('-', $target);
        $vs = $toolsets[$php];
        $search = $pecl ? $compatible[$vs] : [$vs, 'nocrt'];
        $packages = $lists[$paths[$target]][$arch] ?? null;
        if (!$packages) {
            unset($pending[$target]);
            continue;
        }
        foreach ($libraries as $name => $constraint) {
            $version = libraryVersion($packages, $name, $php, $search, $pecl);
            if ($version === null) {
                continue;
            }
            unset($pending[$target][$name]);
            try {
                if (!Semver::satisfies($version, $constraint)) {
                    fwrite(STDERR, "Skipping PHP $php $arch: lib-$name $version does not satisfy $constraint\n");
                    $excluded[] = $target;
                    unset($pending[$target]);
                    break;
                }
            } catch (UnexpectedValueException $e) {
                fwrite(STDERR, "Unable to compare lib-$name $version with $constraint\n");
            }
        }
        if (empty($pending[$target])) {
            unset($pending[$target]);
        }
    }
}

echo implode(' ', $excluded);
