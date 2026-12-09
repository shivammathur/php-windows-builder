--TEST--
Yaf custom method entries have valid argument counts and runtime behavior
--EXTENSIONS--
yaf
--FILE--
<?php
foreach ((new ReflectionExtension('yaf'))->getClasses() as $class) {
    foreach ($class->getMethods() as $method) $method->getParameters();
}
$method = new ReflectionMethod(Yaf_Application::class, 'environ');
if ($method->getNumberOfParameters() !== 0) throw new Exception('Invalid environ argument count');
$values = ['smoke' => 42];
$config = new Yaf_Config_Simple($values);
if ($config->get('smoke') !== 42 || $config->count() !== 1) throw new Exception('Config access failed');
$request = new Yaf_Request_Simple('CLI', 'Index', 'Index', 'index');
if ($request->getMethod() !== 'CLI') throw new Exception('Request construction failed');
echo "OK\n";
?>
--EXPECT--
OK
