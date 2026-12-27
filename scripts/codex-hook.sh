#!/bin/sh
# Bundled first-launch installer. Also usable from the terminal for repair/removal.
set -eu
here=$(CDPATH= cd -P "$(dirname "$0")" && pwd)
app="$here/../MacOS/GlintIsland"
if [ ! -x "$app" ]; then
  app="$here/../dist/GlintIsland.app/Contents/MacOS/GlintIsland"
fi
case "${1:-install}" in
  install|remove) exec "$app" --codex-hook "${1:-install}" ;;
  *) echo 'Usage: codex-hook.sh [install|remove]' >&2; exit 64 ;;
esac
