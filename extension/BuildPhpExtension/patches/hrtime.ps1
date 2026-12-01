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
@'
--TEST--
HRTime argument metadata, inherited properties, default units and shutdown
--EXTENSIONS--
hrtime
--FILE--
<?php
function verify($condition) { if (!$condition) throw new Exception('HRTime smoke failed'); }
class SmokeWatch extends HRTime\StopWatch { public string $label = 'ready'; }
$watch = new SmokeWatch();
verify($watch->label === 'ready');
verify($watch->getElapsedTime() === $watch->getElapsedTime(HRTime\Unit::SECOND));
$watch->start();
verify($watch->isRunning());
usleep(1000);
$watch->stop();
verify(!$watch->isRunning() && $watch->getElapsedTicks() > 0);
verify($watch->getLastElapsedTime() === $watch->getLastElapsedTime(HRTime\Unit::SECOND));
verify(HRTime\PerformanceCounter::getFrequency() > 0);
$start = HRTime\PerformanceCounter::getTicks();
verify(HRTime\PerformanceCounter::getTicksSince($start) >= 0);
foreach ((new ReflectionExtension('hrtime'))->getClasses() as $class) {
    foreach ($class->getMethods() as $method) $method->getParameters();
}
verify((new ReflectionMethod(HRTime\PerformanceCounter::class, 'getTicksSince'))->getNumberOfRequiredParameters() === 1);
unset($watch);
echo "OK\n";
?>
--EXPECT--
OK
'@ | Set-Content -LiteralPath tests/php86_smoke.phpt -Encoding utf8
