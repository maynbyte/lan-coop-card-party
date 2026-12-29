#!/usr/bin/env bash
set -euo pipefail
mkdir -p /tmp/godot "$HOME/.local/share/godot/export_templates/4.8.stable" build
curl -fsSL "https://github.com/godotengine/godot/releases/download/4.8-stable/Godot_v4.8-stable_linux.x86_64.zip" -o /tmp/godot/godot.zip
unzip -q -o /tmp/godot/godot.zip -d /tmp/godot
chmod +x "$GODOT_BIN"
curl -fsSL "https://github.com/godotengine/godot/releases/download/4.8-stable/Godot_v4.8-stable_export_templates.tpz" -o /tmp/godot/templates.tpz
unzip -q -o -j /tmp/godot/templates.tpz "templates/android*" "templates/version.txt" -d "$HOME/.local/share/godot/export_templates/4.8.stable"
# Hosted runner has SDK manager and platform-tools; install the exact build tools we use.
"$ANDROID_HOME/cmdline-tools/latest/bin/sdkmanager" "build-tools;36.1.0" >/dev/null
printf 'ANDROID_BUILD_TOOLS=%s\n' "$ANDROID_HOME/build-tools/36.1.0" >> "$GITHUB_ENV"
