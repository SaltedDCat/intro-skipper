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

project=IntroSkipper/IntroSkipper.csproj
tfm=$(dotnet msbuild "$project" -getProperty:TargetFramework)
commit=$(git rev-parse HEAD)
name="intro-skipper-v$version"
source_file=IntroSkipper/Helper/Commit.cs
backup=$(mktemp)
cp "$source_file" "$backup"
trap 'cp "$backup" "$source_file" && rm -f "$backup"' EXIT
sed "s/string\.Empty/\"$commit\"/" "$backup" > "$source_file"
dotnet build "$project" -c Release --no-restore \
  -p:Version="$version" -p:AssemblyVersion="$version" -p:FileVersion="$version"

mkdir -p dist
zip -j -FS "dist/$name.zip" "IntroSkipper/bin/Release/$tfm/IntroSkipper.dll"
(cd dist && sha256sum "$name.zip" > "$name.zip.sha256")
if [[ -n ${GITHUB_ENV:-} ]]; then
  printf 'PLUGIN_VERSION=%s\nPACKAGE_NAME=%s\n' "$version" "$name" >> "$GITHUB_ENV"
fi
