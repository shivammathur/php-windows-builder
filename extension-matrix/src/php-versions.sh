#!/usr/bin/env bash

function compare_versions() {
    local version1="$1"
    local version2="$2"

    first_sorted=$(printf "%s\n%s\n" "$version1" "$version2" | sort -V | head -n 1)

    if [ "$first_sorted" == "$version1" ]; then
        if [ "$version1" == "$version2" ]; then
            echo 0
        else
            echo -1
        fi
    else
        echo 1
    fi
}

function filter_versions() {
    local min_version=$1
    local max_version=$2
    local versions=("${@:3}")
    local filtered=()

    for version in "${versions[@]}"; do
        low=$(compare_versions "$version" "$min_version")
        high=$(compare_versions "$version" "$max_version")
        if [ "$low" -ge 0 ] && [ "$high" -le 0 ]; then
            filtered+=("$version")
        fi
    done

    echo "${filtered[@]}" | tr ' ' ','
}

function get_extension() {
  local directory=$1
  if [ -n "$EXTENSION_URL" ]; then
    # TODO: Remove this after PECL is deprecated
    if [[ "$EXTENSION_URL" = *"pecl.php.net"* ]] && [ -n "$EXTENSION_REF" ]; then
      extension="$(basename "$EXTENSION_URL")"
      curl -o "$directory/$extension-$EXTENSION_REF.tgz" -sL "https://pecl.php.net/get/$extension-$EXTENSION_REF.tgz"
      if ! [ -e "$directory/$extension-$EXTENSION_REF.tgz" ] || file "$directory/$extension-$EXTENSION_REF.tgz" | grep -q HTML; then
        extension_upper="$(echo "$extension" | tr '[:lower:]' '[:upper:]')"
        curl -o "$directory/$extension-$EXTENSION_REF.tgz" -sL "https://pecl.php.net/get/$extension_upper-$EXTENSION_REF.tgz"
      fi
      if ! [ -e "$directory/$extension-$EXTENSION_REF.tgz" ] || file "$directory/$extension-$EXTENSION_REF.tgz" | grep -q HTML; then
        echo "Extension $extension not found on PECL"
        exit 1
      fi
      tar -xzf "$directory/$extension-$EXTENSION_REF.tgz" -C "$directory"
      cp -a "$directory/$extension-$EXTENSION_REF"/* "$directory"
    else
      [ -n "$AUTH_TOKEN" ] && EXTENSION_URL="https://${AUTH_TOKEN}@${EXTENSION_URL/https:\/\/}"
      git -C "$directory" init
      git -C "$directory" remote add origin "$EXTENSION_URL"
      git -C "$directory" fetch --depth=1 origin "$EXTENSION_REF"
      git -C "$directory" checkout FETCH_HEAD
    fi
  fi
}

function get_extension_metadata() {
  local directory=$1 composer_json package_xml
  if ! get_extension "$directory" > /dev/null 2>&1; then
    echo "Could not fetch the extension source" >&2
    return 1
  fi

  # Prefer the extension's own metadata over nested examples and dependencies.
  if [[ -f "$directory/composer.json" ]] && jq -e '.type == "php-ext"' "$directory/composer.json" >/dev/null; then
    echo "$directory/composer.json"
    return
  fi
  while IFS= read -r composer_json; do
    if jq -e '.type == "php-ext"' "$composer_json" >/dev/null; then
      echo "$composer_json"
      return
    fi
  done < <(find "$directory" -mindepth 2 -type f -name composer.json ! -path '*/vendor/*')

  while IFS= read -r package_xml; do
    if grep -q '<php>' "$package_xml"; then
      echo "$package_xml"
      return
    fi
  done < <(find "$directory" -type f -name 'package*.xml')

  echo "No composer.json with type php-ext or package.xml found" >&2
  return 1
}

function get_php_versions() {
  local metadata=$1 php_versions=$2 constraint script_dir
  script_dir="$(dirname "${BASH_SOURCE[0]}")"
  if [[ "$metadata" == */composer.json ]]; then
    constraint=$(jq -r '.require.php // "*"' "$metadata")
    php "$script_dir"/semver/semver.phar composer.json "$constraint" "$php_versions"
  else
    php "$script_dir"/semver/semver.phar package.xml "$metadata" "$php_versions"
  fi
}

# Skip all package lookups unless the extension declares a versioned library.
function get_incompatible_targets() {
  local composer_json=$1 requirements
  shift
  requirements=$(jq -c '(.require // {}) | with_entries(
    select((.key | startswith("lib-")) and (.value | type == "string") and .value != "*") |
    .key |= ltrimstr("lib-")
  )' "$composer_json") || return 1
  [[ "$requirements" != '{}' ]] || return 0

  php "$(dirname "${BASH_SOURCE[0]}")/library-versions.php" "$requirements" "$@"
}
