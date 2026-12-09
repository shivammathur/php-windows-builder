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
