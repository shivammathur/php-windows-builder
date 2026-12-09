# VS2019 used by PHP 8.2/8.3 does not support empty C initializers.
$file = 'php-upb.c'
if (Test-Path -LiteralPath $file) {
    $content = Get-Content -LiteralPath $file -Raw -Encoding utf8
    $patchedContent = $content.Replace('(upb_tabent){}', '(upb_tabent){0}')
    if ($patchedContent -cne $content) {
        Set-Content -LiteralPath $file -Value $patchedContent -NoNewline -Encoding utf8
    }
}
