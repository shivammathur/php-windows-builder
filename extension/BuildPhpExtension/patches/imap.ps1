if ($PhpVersion -ge '8.6') {
    $content = Get-Content php_imap.c -Raw
    $content = $content -replace '(?s)(if \(headers && ZSTR_LEN\(headers\)\) \{.*?\})\s*if \((TSendMail\([^;]+?), bufferCc, bufferBcc, rpath \? ZSTR_VAL\(rpath\) : NULL\) != SUCCESS\)', @'
if (bufferBcc && *bufferBcc) {
		bufferLen += strlen(bufferBcc) + 7;
		bufferHeader = safe_erealloc(bufferHeader, bufferLen, 1, 1);
		strlcat(bufferHeader, "Bcc: ", bufferLen + 1);
		strlcat(bufferHeader, bufferBcc, bufferLen + 1);
		strlcat(bufferHeader, "\r\n", bufferLen + 1);
	}
	$1
	zend_string *ini_name = ZSTR_INIT_LITERAL("sendmail_from", false);
	const char *current_from = zend_ini_string("sendmail_from", sizeof("sendmail_from") - 1, false);
	zend_string *saved_from = current_from ? zend_string_init(current_from, strlen(current_from), false) : NULL;
	if (rpath && ZSTR_LEN(rpath)) {
		zend_alter_ini_entry(ini_name, rpath, PHP_INI_USER, PHP_INI_STAGE_RUNTIME);
	}
	int mail_result = $2);
	if (rpath && ZSTR_LEN(rpath)) {
		if (saved_from) {
			zend_alter_ini_entry(ini_name, saved_from, PHP_INI_USER, PHP_INI_STAGE_RUNTIME);
		} else {
			zend_restore_ini_entry(ini_name, PHP_INI_STAGE_RUNTIME);
		}
	}
	if (saved_from) zend_string_release(saved_from);
	zend_string_release(ini_name);
	if (mail_result != SUCCESS)
'@
    Set-Content php_imap.c $content -NoNewline
}
