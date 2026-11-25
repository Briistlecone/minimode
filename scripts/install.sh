#!/bin/zsh
# Build MiniMode from source and install it for the current user.
#   ./scripts/install.sh
# Needs the Xcode Command Line Tools (xcode-select --install).
set -e
cd "$(dirname "$0")/.."
./scripts/build.sh
pkill -x MiniMode 2>/dev/null || true
mkdir -p ~/Applications ~/.local/bin
rm -rf ~/Applications/MiniMode.app
ditto build/MiniMode.app ~/Applications/MiniMode.app
ln -sf ~/Applications/MiniMode.app/Contents/Resources/minimode ~/.local/bin/minimode
echo "Installed ~/Applications/MiniMode.app and ~/.local/bin/minimode"
[[ ":$PATH:" == *":$HOME/.local/bin:"* ]] || echo "Tip: add ~/.local/bin to your PATH to use the 'minimode' command."
if [[ ! -e /etc/sudoers.d/minimode ]]; then
  echo
  ~/.local/bin/minimode setup
fi
open ~/Applications/MiniMode.app
