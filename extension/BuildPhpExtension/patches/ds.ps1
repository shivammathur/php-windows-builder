if (Test-Path src/ds/ds_seq.c) {
    $content = Get-Content config.w32 -Raw
    $content = [regex]::Replace($content, '(?s)(ds_src\("(?<directory>[^"]+)",\s*)\[[^\]]+\]', {
        param($match)
        $files = Get-ChildItem ("src" + $match.Groups['directory'].Value) -Filter '*.c' |
            Sort-Object Name | ForEach-Object { '"' + $_.Name + '"' }
        return $match.Groups[1].Value + '[' + ($files -join ', ') + ']'
    })
    Set-Content config.w32 -Value $content -NoNewline
}
