#!/usr/bin/env bash
set -euo pipefail

version=$(bash .github/scripts/release-version.sh "$1")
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
