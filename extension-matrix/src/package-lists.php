<?php

// The series and PECL indexes list one archive per line. The fallback
// directories use links to the same archive names.
function parsePackageList(string $content): array
{
    $pattern = '~(?:^|href=")([\w.-]+?)-(\d+(?:\.\d+){0,3}(?:(?:rc|b)\d+|[a-z])?)'
        . '(?:\.?pl\d+)?(?:-\d+(?:\.\d+)?)*-(vc\d+|vs\d+|nocrt)-(x64|x86|arm64)\.zip(?="|\s*$)~im';
    preg_match_all($pattern, $content, $matches, PREG_SET_ORDER);

    $packages = [];
    foreach ($matches as $match) {
        [, $name, $version, $toolset, $arch] = array_map('strtolower', $match);
        // Composer represents OpenSSL 1.1.1w as 1.1.1.23 and libjpeg 9c as 9.3.
        // Leave nonstandard versions such as c-client 2007f unverified.
        if (preg_match('/[a-z]$/', $version)) {
            if ($name !== 'openssl' && $name !== 'libjpeg') {
                continue;
            }
            $version = substr($version, 0, -1) . '.' . (ord(substr($version, -1)) - ord('a') + 1);
        }
        $packages[$arch][$toolset][$name][] = $version;
    }
    return $packages;
}

// Check each transfer independently. A failed or truncated response must never
// become a partial package list, even if the other requests succeed.
function downloadPackageLists(array $paths): array
{
    $lists = [];
    $multi = curl_multi_init();
    foreach (array_chunk(array_unique($paths), 4) as $batch) {
        foreach ($batch as $path) {
            $handle = curl_init('https://downloads.php.net/~windows/' . $path);
            curl_setopt_array($handle, [
                CURLOPT_PRIVATE => $path,
                CURLOPT_RETURNTRANSFER => true,
                CURLOPT_FOLLOWLOCATION => true,
                CURLOPT_CONNECTTIMEOUT => 4,
                CURLOPT_TIMEOUT => 12,
            ]);
            curl_multi_add_handle($multi, $handle);
        }

        do {
            $status = curl_multi_exec($multi, $running);
            if ($status !== CURLM_OK) {
                fwrite(STDERR, "Package lookup failed: " . curl_multi_strerror($status) . "\n");
                return $lists;
            }
            if ($running && curl_multi_select($multi) === -1) {
                usleep(1000);
            }
        } while ($running);

        while ($info = curl_multi_info_read($multi)) {
            $handle = $info['handle'];
            $path = curl_getinfo($handle, CURLINFO_PRIVATE);
            $code = curl_getinfo($handle, CURLINFO_HTTP_CODE);
            if ($info['result'] !== CURLE_OK) {
                $error = curl_error($handle) ?: curl_strerror($info['result']);
            } elseif ($code !== 200) {
                $error = "HTTP $code";
            } else {
                $packages = parsePackageList(curl_multi_getcontent($handle));
                if ($packages) {
                    $lists[$path] = $packages;
                } else {
                    $error = 'no recognizable packages';
                }
            }
            if (!isset($lists[$path])) {
                fwrite(STDERR, "Cannot verify $path ($error). Keeping unverified targets.\n");
            }
            curl_multi_remove_handle($multi, $handle);
        }
    }
    return $lists;
}
