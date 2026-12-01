(Get-Content src\memcache_pool.h) | ForEach-Object { $_ -replace 'win32/php_stdint.h', 'stdint.h' } | Set-Content src\memcache_pool.h
(Get-Content src\memcache_binary_protocol.c) | ForEach-Object { $_ -replace 'win32/php_stdint.h', 'stdint.h' } | Set-Content src\memcache_binary_protocol.c

if ($PhpVersion -ge '8.6' -and (Get-Content src\memcache_session.c -Raw) -notmatch 'PS_VALIDATE_SID_FUNC\(memcache\)') {
    # Backport the session handlers from upstream release 8.6 (PR #122).
    Invoke-WebRequest -Uri "https://raw.githubusercontent.com/websupport-sk/pecl-memcache/b2f03e8789375133a744323b7a0a47755c733480/src/memcache_session.c" -OutFile src\memcache_session.c -ErrorAction Stop
}
