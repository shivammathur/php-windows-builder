$path = 'config.w32'
$content = Get-Content -LiteralPath $path -Raw
$original = $content
$features = [ordered]@{
    HAS_RD_KAFKA_CONSUMER_GROUP_METADATA_NEW_WITH_GENID = 'rd_kafka_consumer_group_metadata_new_with_genid'
    HAS_RD_KAFKA_CONSUMER_GROUP_METADATA_GETTERS = 'rd_kafka_consumer_group_metadata_group_id'
}

foreach ($feature in $features.Keys) {
    $definition = "AC_DEFINE('$feature', 1, '');"
    $check = 'CHECK_FUNC_IN_HEADER("rdkafka.h", "' + $features[$feature] + '", PHP_PHP_BUILD + "\\include\\librdkafka")'
    if ($content.Contains($definition) -and -not $content.Contains($check)) {
        $replacement = @"
if ($check) {
            $definition
        }
"@
        $content = $content.Replace($definition, $replacement)
    }
}

if ($content -ne $original) {
    Set-Content -LiteralPath $path -Value $content
}
