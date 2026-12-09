Invoke-WebRequest -Uri "https://github.com/php/pecl-datetime-hrtime/archive/53fed8cf2cf57f5df8c22e9b0bb50a44a75571c2.zip" -OutFile "$ENV:TEMP/hrtime.zip"
Expand-Archive -Path "$ENV:TEMP/hrtime.zip" -DestinationPath "$ENV:TEMP"
Copy-Item -Path $env:TEMP/pecl-datetime-hrtime-53fed8cf2cf57f5df8c22e9b0bb50a44a75571c2/* -Destination (Get-Location).Path -Recurse -Force

# Every method needs argument metadata, including methods with no arguments.
# PHP 8.6 owns and frees internal argument metadata during module shutdown.
$file = 'hrtime.c'
$content = Get-Content -LiteralPath $file -Raw
$arginfo = @'
ZEND_BEGIN_ARG_INFO_EX(arginfo_hrtime_none, 0, 0, 0)
ZEND_END_ARG_INFO()

ZEND_BEGIN_ARG_INFO_EX(arginfo_hrtime_ticks_since, 0, 0, 1)
    ZEND_ARG_INFO(0, start)
ZEND_END_ARG_INFO()

ZEND_BEGIN_ARG_INFO_EX(arginfo_hrtime_elapsed_time, 0, 0, 0)
    ZEND_ARG_INFO(0, unit)
ZEND_END_ARG_INFO()

'@
$content = $content.Replace('const zend_function_entry PerformanceCounter_methods[]', $arginfo + "`nconst zend_function_entry PerformanceCounter_methods[]")
$content = $content -replace '(PHP_ME\((?:PerformanceCounter|StopWatch),\s*\w+,\s*)NULL,', '${1}arginfo_hrtime_none,'
$content = $content.Replace('getTicksSince, arginfo_hrtime_none', 'getTicksSince, arginfo_hrtime_ticks_since')
$content = $content.Replace('getElapsedTime, arginfo_hrtime_none', 'getElapsedTime, arginfo_hrtime_elapsed_time')
$content = $content.Replace('getLastElapsedTime, arginfo_hrtime_none', 'getLastElapsedTime, arginfo_hrtime_elapsed_time')
# Allocate and initialize declared properties when StopWatch is subclassed.
$content = $content.Replace('ecalloc(1, sizeof(struct ze_stop_watch_obj))', 'ecalloc(1, sizeof(struct ze_stop_watch_obj) + zend_object_properties_size(ze))')
$content = $content.Replace('zswo->zo.handlers = &default_hrtime_handlers;', 'object_properties_init(&zswo->zo, ze);' + "`n`t" + 'zswo->zo.handlers = &default_hrtime_handlers;')
$content = $content.Replace('zend_long unit;', 'zend_long unit = HRTIME_SECOND;')
Set-Content -LiteralPath $file -Value $content -Encoding utf8 -NoNewline

# Exercise the repaired startup and runtime paths before packaging.
New-Item -ItemType Directory -Path tests -Force > $null
Copy-Item -LiteralPath "$PSScriptRoot/hrtime/php86_smoke.phpt" -Destination tests/php86_smoke.phpt -Force
