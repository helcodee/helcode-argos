#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEST="${XDG_CONFIG_HOME:-$HOME/.config}/argos"

mkdir -p "$DEST"

for file in "$ROOT"/argos/*.sh; do
  target="$DEST/$(basename "$file")"
  if [ -e "$target" ] && [ ! -L "$target" ]; then
    backup="$target.bak.$(date +%Y%m%d-%H%M%S)"
    mv "$target" "$backup"
    echo "backup: $backup"
  fi
  ln -sf "$file" "$target"
  echo "linked: $target"
done

echo
echo "Argos scripts installed. Reload Argos:"
echo "  gnome-extensions disable argos@pew.worldwidemann.com"
echo "  gnome-extensions enable argos@pew.worldwidemann.com"
