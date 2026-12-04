#!/usr/bin/env bash
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
DEST="${XDG_CONFIG_HOME:-$HOME/.config}/argos"
MODE="link"
UNINSTALL=0
SELECTED=()

usage() {
  cat <<'EOF'
Usage: ./install.sh [--copy] [--uninstall] [panel...]

Panels:
  net       Tailscale, home server, site certificate
  ops       failed units, disk, RAM, Fedora updates
  oc        OpenCode Go limits
  all       all three panels (default when no panel is given)

Options:
  --copy        copy files instead of creating symlinks
  --uninstall   remove the selected panels from ~/.config/argos
  -h, --help    show this help

Examples:
  ./install.sh net
  ./install.sh ops oc
  ./install.sh --copy all
  ./install.sh --uninstall net
EOF
}

panel_file() {
  case "$1" in
    net) echo "net.1m.sh" ;;
    ops) echo "ops.5m.sh" ;;
    oc|opencode) echo "opencode-go.5m.sh" ;;
    *) return 1 ;;
  esac
}

while [ "$#" -gt 0 ]; do
  case "$1" in
    --copy) MODE="copy" ;;
    --uninstall) UNINSTALL=1 ;;
    -h|--help) usage; exit 0 ;;
    all) SELECTED+=("net" "ops" "oc") ;;
    net|ops|oc|opencode) SELECTED+=("$1") ;;
    *) echo "Unknown panel: $1" >&2; usage >&2; exit 2 ;;
  esac
  shift
done

if [ "${#SELECTED[@]}" -eq 0 ]; then
  SELECTED=("net" "ops" "oc")
fi

mkdir -p "$DEST"

for panel in "${SELECTED[@]}"; do
  file="$(panel_file "$panel")"
  target="$DEST/$file"

  if [ "$UNINSTALL" -eq 1 ]; then
    rm -f "$target"
    echo "removed: $target"
    continue
  fi

  if [ ! -f "$ROOT/argos/$file" ]; then
    echo "missing file: $ROOT/argos/$file" >&2
    exit 1
  fi

  if [ "$MODE" = "copy" ]; then
    if [ -L "$target" ]; then
      rm -f "$target"
    elif [ -e "$target" ]; then
      backup="$target.bak.$(date +%Y%m%d-%H%M%S)"
      mv "$target" "$backup"
      echo "backup: $backup"
    fi
    cp "$ROOT/argos/$file" "$target"
    chmod +x "$target"
    echo "copied: $target"
  else
    if [ -e "$target" ] && [ ! -L "$target" ]; then
      backup="$target.bak.$(date +%Y%m%d-%H%M%S)"
      mv "$target" "$backup"
      echo "backup: $backup"
    fi
    ln -sf "$ROOT/argos/$file" "$target"
    echo "linked: $target"
  fi
done

if [ "$UNINSTALL" -eq 0 ]; then
  echo
  echo "Reload Argos:"
  echo "  gnome-extensions disable argos@pew.worldwidemann.com"
  echo "  gnome-extensions enable argos@pew.worldwidemann.com"
fi
