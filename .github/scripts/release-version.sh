#!/usr/bin/env bash
set -euo pipefail

# Accept v12.1.1.0, 12.1.1.0 and the upstream form 12.1/v12.1.1.0.
tag=${1:?Expected a version tag}
line=$(jq -er .version build.json)
version=${tag#"$line/"}
version=${version#v}
if [[ ! $version =~ ^[0-9]+\.[0-9]+\.[0-9]+(\.[0-9]+)?$ || $version != "$line".* ]]; then
  echo "Expected a release tag for $line, got $tag" >&2
  exit 1
fi
if [[ $version == "$line".+([0-9]) ]]; then
  version+=.0
fi

printf '%s\n' "$version"
