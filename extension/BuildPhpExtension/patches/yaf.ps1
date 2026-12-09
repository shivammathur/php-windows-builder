# Internal and userland argument metadata have different layouts in PHP 8.6.
$file = 'php_yaf.h'
$content = Get-Content -LiteralPath $file -Raw
$content = $content.Replace('sizeof(struct _zend_arg_info)', 'sizeof(struct _zend_internal_arg_info)')
Set-Content -LiteralPath $file -Value $content -Encoding utf8 -NoNewline

# Exercise the repaired startup and runtime paths before packaging.
New-Item -ItemType Directory -Path tests -Force > $null
Copy-Item -LiteralPath "$PSScriptRoot/yaf/php86_smoke.phpt" -Destination tests/php86_smoke.phpt -Force
