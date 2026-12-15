#!/usr/bin/env bash
set -euo pipefail
root="$(cd "$(dirname "$0")/.." && pwd)"
products="${1:?Pass the Swift release products directory}"
app="${2:?Pass the built app bundle with the embedded runtime}"
scratch="$(mktemp -d "${TMPDIR:-/tmp}/gpt-niang-ui.XXXXXX")"
trap 'rm -rf "$scratch"' EXIT
sdk="${GPT_NIANG_SDK:-$(xcrun --show-sdk-path)}"
sources="$root/macos/Sources/GPTNiangMac"
swiftc -D USAGE_STANDALONE -sdk "$sdk" -target "$(uname -m)-apple-macosx13.0" \
  -I "$products" "$products/GPTNiangCore.o" "$products/GPTNiangUpdate.o" \
  "$sources"/{WidgetModel,AudioImport,CharacterLibrary,CharacterInteraction,SystemMusicCapture,MusicController,CompletionNotifications,UsageStore,UsageView}.swift \
  "$root/macos/Tests/GPTNiangMacTests/UsageIntegration.swift" -o "$scratch/check-usage"
cp -R "$products/GPTNiangMac_GPTNiangCore.bundle" "$scratch/"
env -u GPT_NIANG_NODE "$scratch/check-usage" "$app/Contents/Resources" "$scratch" --codex-home "$scratch/离线测试 & home"
