#!/usr/bin/env bash
set -euo pipefail

tag=${1:?Expected a version tag}
timestamp=${2:-$(date -u +%Y-%m-%dT%H:%M:%SZ)}
version=$(bash .github/scripts/release-version.sh "$tag")
name="intro-skipper-v$version"
repo="${GITHUB_REPOSITORY:?Expected owner/repository}"
url="https://github.com/$repo/releases"

# Read the resolved dependency from the same release, even when refreshing an old tag.
abi=$(jq -er '
  [.packages[] | select(.name == "Jellyfin.Controller") | .versionInfo] | unique
  | if length == 1 and (.[0] | test("^[0-9]+[.][0-9]+[.][0-9]+$"))
    then .[0] + ".0" else error("Expected one Jellyfin.Controller version") end
' "dist/$name.spdx.json")

# Jellyfin validates the downloaded ZIP with MD5. Keep SHA-256 for independent verification.
(cd dist && sha256sum -c "$name.zip.sha256")
checksum=$(md5sum "dist/$name.zip" | cut -d' ' -f1)
jq -n \
  --arg owner "${repo%%/*}" \
  --arg image "https://raw.githubusercontent.com/$repo/refs/tags/$tag/images/logo.png" \
  --arg version "$version" --arg abi "$abi" --arg timestamp "$timestamp" \
  --arg changelog "[Release notes]($url/tag/$tag)" \
  --arg source "$url/download/$tag/$name.zip" --arg checksum "$checksum" \
  '[{
    guid: "c83d86bb-a1e0-4c35-a113-e2101cf4ee6b",
    name: "Intro Skipper",
    overview: "Detect intros and credits, including Jellyfin STRM shortcuts.",
    description: "Automatically detects skippable segments. Enable Process Shortcut Videos in the plugin settings to scan .strm files.",
    owner: $owner,
    category: "MoviesAndShows",
    imageUrl: $image,
    versions: [{
      version: $version,
      changelog: $changelog,
      targetAbi: $abi,
      sourceUrl: $source,
      checksum: $checksum,
      timestamp: $timestamp
    }]
  }]' > dist/manifest.json
