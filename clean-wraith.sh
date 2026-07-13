#!/usr/bin/env bash
set -e

CYAN='\033[0;36m'
GREEN='\033[0;32m'
RED='\033[0;31m'
YELLOW='\033[1;33m'
NC='\033[0m'

info()  { echo -e "${CYAN}→${NC} $1"; }
ok()    { echo -e "${GREEN}✓${NC} $1"; }
warn()  { echo -e "${YELLOW}⚠${NC} $1"; }

FORCE=false
[[ "$1" == "-f" || "$1" == "--force" ]] && FORCE=true

echo ""
echo "  Wraith Band — Cleanup"
echo "  Removes everything installed by install-wraith.sh"
echo ""

# Remove wraith agent
if [ -d "$HOME/.wraith" ]; then
    rm -rf "$HOME/.wraith"
    ok "Removed ~/.wraith"
fi

# Remove symlink
if [ -L "$HOME/.local/bin/wraith" ]; then
    rm -f "$HOME/.local/bin/wraith"
    ok "Removed ~/.local/bin/wraith symlink"
fi

# Remove systemd service
if [ -f "$HOME/.config/systemd/user/wraith-gateway.service" ]; then
    systemctl --user stop wraith-gateway 2>/dev/null || true
    systemctl --user disable wraith-gateway 2>/dev/null || true
    rm -f "$HOME/.config/systemd/user/wraith-gateway.service"
    systemctl --user daemon-reload 2>/dev/null || true
    ok "Removed systemd service"
fi

# Remove opencode config
if [ -d "$HOME/.config/opencode" ]; then
    rm -rf "$HOME/.config/opencode"
    ok "Removed ~/.config/opencode"
fi

# Remove opencode binary
if command -v opencode &>/dev/null; then
    sudo rm -f "$(which opencode)"
    ok "Removed opencode binary"
fi

echo ""
echo -e "${GREEN}  Cleanup complete.${NC}"
echo ""