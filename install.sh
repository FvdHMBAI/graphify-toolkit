#!/usr/bin/env bash
# Graphify Toolkit installer
# Installs core scripts and orchestration tools to PATH
set -uo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
INSTALL_DIR="${GRAPHIFY_INSTALL_DIR:-$HOME/.local/bin}"

echo "Graphify Toolkit — Installer"
echo ""

# Check dependencies
MISSING=""
command -v jq >/dev/null 2>&1 || MISSING="${MISSING} jq"
command -v python3 >/dev/null 2>&1 || MISSING="${MISSING} python3"

if [[ -n "$MISSING" ]]; then
  echo "Missing dependencies:$MISSING"
  echo ""
  echo "Install with:"
  echo "  Ubuntu/Debian: sudo apt install$MISSING"
  echo "  macOS:         brew install$MISSING"
  echo ""
  exit 1
fi

# Create install directory
mkdir -p "$INSTALL_DIR"

# Install core scripts
echo "Installing core scripts to $INSTALL_DIR..."
for script in "$SCRIPT_DIR"/core/*.sh; do
  [[ -f "$script" ]] || continue
  name=$(basename "$script")
  cp "$script" "$INSTALL_DIR/$name"
  chmod +x "$INSTALL_DIR/$name"
  echo "  $name"
done

# Install bin scripts
echo "Installing orchestration tools..."
for script in "$SCRIPT_DIR"/bin/*.sh; do
  [[ -f "$script" ]] || continue
  name=$(basename "$script")
  cp "$script" "$INSTALL_DIR/$name"
  chmod +x "$INSTALL_DIR/$name"
  echo "  $name"
done

echo ""

# Check PATH
if ! echo "$PATH" | grep -q "$INSTALL_DIR"; then
  echo "NOTE: $INSTALL_DIR is not in your PATH."
  echo "Add it with:"
  echo "  echo 'export PATH=\"$INSTALL_DIR:\$PATH\"' >> ~/.bashrc"
  echo ""
fi

echo "Done. Run 'graphify-core.sh /path/to/project' to build your first graph."
