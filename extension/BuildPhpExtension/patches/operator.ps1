# Register the module globals used by OpG(); the TS build otherwise accesses
# an unallocated globals slot while installing its opcode handlers.
$file = 'operator.c'
$content = Get-Content -LiteralPath $file -Raw
$rinit = @'
PHP_RINIT_FUNCTION(operator)
{
#if defined(ZTS) && defined(COMPILE_DL_OPERATOR)
    ZEND_TSRMLS_CACHE_UPDATE();
#endif
    return SUCCESS;
}

'@
$content = $content.Replace('/* {{{ operator_module_entry */', $rinit + "`n/* {{{ operator_module_entry */")
$content = $content.Replace('NULL,                           /* PHP_RINIT - Request initialization */', 'PHP_RINIT(operator),             /* PHP_RINIT - Request initialization */')
$content = $content.Replace('STANDARD_MODULE_PROPERTIES', @'
PHP_MODULE_GLOBALS(operator),
        PHP_GINIT(operator),
        NULL,
        NULL,
        STANDARD_MODULE_PROPERTIES_EX
'@)
Set-Content -LiteralPath $file -Value $content -Encoding utf8 -NoNewline

$file = 'operator.h'
$content = Get-Content -LiteralPath $file -Raw
$content = $content.Replace('    operator_globals->debug;', @'
#if defined(ZTS) && defined(COMPILE_DL_OPERATOR)
    ZEND_TSRMLS_CACHE_UPDATE();
#endif
    operator_globals->debug = 0;
'@)
Set-Content -LiteralPath $file -Value $content -Encoding utf8 -NoNewline

$file = 'operator_macros.h'
$content = Get-Content -LiteralPath $file -Raw
$content = $content.Replace('operator_globals->original_##handler##_handler;', 'operator_globals->original_##handler##_handler = NULL;')
Set-Content -LiteralPath $file -Value $content -Encoding utf8 -NoNewline

# Exercise the repaired startup and runtime paths before packaging.
New-Item -ItemType Directory -Path tests -Force > $null
Copy-Item -LiteralPath "$PSScriptRoot/operator/php86_smoke.phpt" -Destination tests/php86_smoke.phpt -Force
