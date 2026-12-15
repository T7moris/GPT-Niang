#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
dest="${1:?Pass the destination for the assembled Mac backend}"
mkdir -p "$dest/runtime" "$dest/.codex-plugin" "$dest/src/core"
for file in "$root"/gpt-niang-usage/runtime/*.mjs; do
  if [[ "$(basename "$file")" != update.mjs ]]; then cp "$file" "$dest/runtime/"; fi
done
cp "$root"/gpt-niang-usage/.codex-plugin/plugin.json "$dest/.codex-plugin/"
cp "$root"/macos/Backend/runtime/*.mjs "$dest/runtime/"
cp "$root"/macos/Backend/src/*.mjs "$dest/src/"
cp "$root"/macos/Backend/src/core/*.mjs "$dest/src/core/"
