#!/usr/bin/env bash
# Встановлення fakecam у ~/.local/bin (без sudo).
#   ./install.sh              встановити
#   ./install.sh --uninstall  видалити
#   curl -fsSL https://raw.githubusercontent.com/Volod3/fake-cam/main/install.sh | bash
set -e

DEST="${PREFIX:-$HOME/.local}/bin"
RAW="https://raw.githubusercontent.com/Volod3/fake-cam/main/fakecam"

if [ "${1:-}" = "--uninstall" ]; then
  rm -f "$DEST/fakecam"
  echo "✔ fakecam видалено з $DEST"
  exit 0
fi

mkdir -p "$DEST"
here="$(cd "$(dirname "${BASH_SOURCE[0]:-$0}")" 2>/dev/null && pwd || echo .)"

if [ -f "$here/fakecam" ]; then
  install -m 755 "$here/fakecam" "$DEST/fakecam"
elif command -v curl >/dev/null 2>&1; then
  curl -fsSL "$RAW" -o "$DEST/fakecam"
  chmod 755 "$DEST/fakecam"
elif command -v wget >/dev/null 2>&1; then
  wget -qO "$DEST/fakecam" "$RAW"
  chmod 755 "$DEST/fakecam"
else
  echo "✖ Потрібен curl або wget." >&2
  exit 1
fi

echo "✔ Встановлено: $DEST/fakecam"
case ":$PATH:" in
  *":$DEST:"*) ;;
  *) echo "⚠ $DEST немає в PATH. Додай у ~/.bashrc або ~/.zshrc:"
     echo "    export PATH=\"$DEST:\$PATH\"" ;;
esac

echo
"$DEST/fakecam" --doctor || true
