#!/usr/bin/env bash
set -euo pipefail
# Official arm64 distribution, hash pinned from Node's v24.24.0 SHASUMS256.txt.
dest="${1:?Pass a runtime cache directory}"
archive=node-v24.24.0-darwin-arm64.tar.gz
mkdir -p "$dest"
if [ ! -f "$dest/$archive" ]; then
  curl -fsSL --retry 3 "https://nodejs.org/dist/v24.24.0/$archive" -o "$dest/$archive.part"
  mv "$dest/$archive.part" "$dest/$archive"
fi
cd "$dest"
echo "a729e07b7a04780eaf657544ab0a6d6c25a64a06f835cbc4caf50d9fe4126e14  $archive" | shasum -a 256 -c -
tar -xzf "$archive" --strip-components=1 node-v24.24.0-darwin-arm64/bin/node node-v24.24.0-darwin-arm64/LICENSE
bin/node -e 'require("node:sqlite")'
