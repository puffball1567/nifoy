#!/usr/bin/env bash
set -euo pipefail

tag=${1:?expected a version tag}
binary=${2:?expected a compiled nifoy executable}
[[ "$tag" =~ ^v[0-9]+\.[0-9]+(\.[0-9]+)?$ ]]
[[ "$(uname -s -m)" == 'Linux x86_64' ]]
version=${tag#v}
if [[ "$version" != *.*.* ]]; then version="$version.0"; fi
test "$("$binary" --version)" = "nifoy $version"

name="nifoy-$tag-linux-amd64"
stage=$(mktemp -d)
trap 'rm -rf "$stage"' EXIT
mkdir -p "$stage/$name" release
install -m 755 "$binary" "$stage/$name/nifoy"
cp -R LICENSE THIRD_PARTY_NOTICES.md licenses "$stage/$name/"
"$stage/$name/nifoy" licenses > "$stage/$name/THIRD_PARTY_LICENSES.txt"
tar --owner=0 --group=0 --numeric-owner -czf "release/$name.tar.gz" -C "$stage" "$name"
(cd release && sha256sum "$name.tar.gz" > "$name.tar.gz.sha256")
