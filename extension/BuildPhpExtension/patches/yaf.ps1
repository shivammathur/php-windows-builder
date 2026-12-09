# Internal and userland argument metadata have different layouts in PHP 8.6.
$file = 'php_yaf.h'
$content = Get-Content -LiteralPath $file -Raw
$content = $content.Replace('sizeof(struct _zend_arg_info)', 'sizeof(struct _zend_internal_arg_info)')
Set-Content -LiteralPath $file -Value $content -Encoding utf8 -NoNewline

# Exercise the repaired startup and runtime paths before packaging.
New-Item -ItemType Directory -Path tests -Force > $null
@'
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
'@ | Set-Content -LiteralPath tests/php86_smoke.phpt -Encoding utf8
