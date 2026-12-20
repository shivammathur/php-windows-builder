#!/usr/bin/env bash

SCRIPT_DIR="$( cd "$( dirname "${BASH_SOURCE[0]}" )" &> /dev/null && pwd )"

. "$SCRIPT_DIR"/php-versions.sh

matrix=();

[ -z "$EXTENSION_URL" ] && EXTENSION_URL="https://github.com/${GITHUB_REPOSITORY:?}"
[ -z "$EXTENSION_REF" ] && EXTENSION_REF="${GITHUB_SHA:?}"

[ -z "$ARCH_LIST" ] && ARCH_LIST="x64,x86"
[ -z "$TS_LIST" ] && TS_LIST="nts,ts"

IFS=',' read -r -a arch_array <<<"${ARCH_LIST// /}"
IFS=',' read -r -a ts_array <<<"${TS_LIST// /}"

vs_json="$SCRIPT_DIR"/../config/vs.json
vs_toolset_json="$SCRIPT_DIR"/../../extension/BuildPhpExtension/config/vs.json
filtered_versions=$(jq -r --arg old "$ALLOW_OLD_PHP_VERSIONS" --arg explicit "$PHP_VERSION_LIST" '
  to_entries | map(
    select($old == "true" or .value.type == "github-hosted") |
    select($explicit != "" or .value.dev != true) | .key
  ) | join(" ")' "$vs_json")

excluded_targets=''
if [[ -z "$PHP_VERSION_LIST" ]]; then
  work_dir=$(mktemp -d) || exit 1
  trap 'rm -rf "$work_dir"' EXIT
  mkdir "$work_dir/source" || exit 1
  metadata=$(get_extension_metadata "$work_dir/source") || exit 1
  PHP_VERSION_LIST=$(get_php_versions "$metadata" "${filtered_versions// /,}") || exit 1
  if [[ "$metadata" == */composer.json && -f "$vs_toolset_json" ]]; then
    excluded_targets=$(get_incompatible_targets "$metadata" \
      "$vs_toolset_json" "$PHP_VERSION_LIST" "${arch_array[@]}") || exit 1
  fi
fi
IFS=',' read -r -a php_version_array <<<"${PHP_VERSION_LIST// /}"

vs_cache_savers=' '
for php_version in "${php_version_array[@]}"; do
  if [[ " $filtered_versions " != *" $php_version "* ]]; then
    continue
  fi
  os=$(jq -r --arg php_version "$php_version" '.[$php_version].os' "$vs_json")
  vs_toolset=''
  if [[ -f "$vs_toolset_json" ]]; then
    vs_toolset=$(jq -r --arg php_version "$php_version" '.php[$php_version] // empty' "$vs_toolset_json")
  fi
  if [[ -z "$vs_toolset" ]]; then
    vs_toolset=$(jq -r --arg php_version "$php_version" '.[$php_version].vs' "$vs_json")
  fi
  for arch in "${arch_array[@]}"; do
    if [[ " $excluded_targets " == *" $php_version-$arch "* ]]; then
      continue
    fi
    for ts in "${ts_array[@]}"; do
      vs_cache_key="$os-$vs_toolset"
      save_vs_cache='false'
      if [[ "$vs_cache_savers" != *" $vs_cache_key "* ]]; then
        save_vs_cache='true'
        vs_cache_savers+="$vs_cache_key "
      fi
      matrix+=("{\"os\": \"$os\", \"php-version\": \"$php_version\", \"arch\": \"$arch\", \"ts\": \"$ts\", \"save-vs-cache\": $save_vs_cache}")
    done
  done
done

if [[ ${#matrix[@]} -eq 0 ]]; then
  echo "No PHP versions found for the specified inputs"
  echo "Please refer to the PHP version support in the README"
  echo "https://github.com/php/php-windows-builder#php-version-support"
  exit 1
fi

# shellcheck disable=SC2001
echo "matrix={\"include\":[$(echo "${matrix[@]}" | sed -e 's|} {|}, {|g')]}" >> "$GITHUB_OUTPUT"
