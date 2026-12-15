#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
scratch="$(mktemp -d "${TMPDIR:-/tmp}/gpt-niang-backend.XXXXXX")"
trap 'rm -rf "$scratch"' EXIT
bash "$root/script/prepare_macos_backend.sh" "$scratch"
# Exercise the actual overlay. The stable updater uses the native Mac helper.
cp -R "$root/gpt-niang-usage/tests" "$scratch/"
rm "$scratch/tests/update.test.mjs"
cp "$root/gpt-niang-usage/package.json" "$scratch/"
cp -R "$root/gpt-niang-usage/assets" "$scratch/"
cp "$root"/macos/Backend/tests/*.test.mjs "$scratch/tests/"
"${GPT_NIANG_NODE:-node}" --test --test-concurrency=1 "$scratch"/tests/*.test.mjs
