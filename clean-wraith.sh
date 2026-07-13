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

echo ""
echo "  Wraith Band — Cleanup"
echo "  Removes everything installed by install-wraith.sh"
echo ""

# Non-interactive unless run directly
if [ -t 0 ]; then
    read -rp "  This will delete ~/.wraith, symlinks, and opencode config. Continue? [y/N] " confirm
    if [[ "$confirm" != "y" && "$confirm" != "Y" ]]; then
        echo "  Aborted."
        exit 1
    fi
else
    warn "Running non-interactively (piped from curl). Cleaning everything..."
fi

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
if [ -t 0 ]; then
    read -rp "  Remove opencode config (~/.config/opencode)? [y/N] " rm_config
else
    rm_config="y"
fi
if [[ "$rm_config" == "y" || "$rm_config" == "Y" ]]; then
    rm -rf "$HOME/.config/opencode"
    ok "Removed ~/.config/opencode"
fi

# Remove opencode binary
if command -v opencode &>/dev/null; then
    if [ -t 0 ]; then
        read -rp "  Remove opencode binary? [y/N] " rm_bin
    else
        rm_bin="n"
    fi
    if [[ "$rm_bin" == "y" || "$rm_bin" == "Y" ]]; then
        sudo rm -f "$(which opencode)"
        ok "Removed opencode binary"
    fi
fi

echo ""
echo -e "${GREEN}  Cleanup complete.${NC}"
echo ""