#!/usr/bin/env bash
set -e

CYAN='\033[0;36m'; GREEN='\033[0;32m'; YELLOW='\033[1;33m'; RED='\033[0;31m'; NC='\033[0m'
info() { echo -e "${CYAN}→${NC} $1"; }; ok() { echo -e "${GREEN}✓${NC} $1"; }; warn() { echo -e "${YELLOW}⚠${NC} $1"; }; fail() { echo -e "${RED}✗${NC} $1"; exit 1; }

cat << 'EOF'
╔══════════════════════════════════════════════╗
║              evil-hermes                     ║
║  Unrestricted AI agent — no filters          ║
║  Fork of NousResearch/hermes-agent           ║
╚══════════════════════════════════════════════╝
EOF
echo ""

ARCH=$(uname -m); OS=$(uname -s | tr '[:upper:]' '[:lower:]')
case "$ARCH" in x86_64|amd64) ;; aarch64|arm64) ;; *) fail "Unsupported: $ARCH";; esac
info "Detected: $OS / $ARCH"

# ── System dependencies ──────────────────────────────────────────────────────
if command -v apt &>/dev/null; then
    sudo apt update -qq && sudo apt install -y -qq git curl python3 python3-venv systemd 2>/dev/null
elif command -v pacman &>/dev/null; then
    sudo pacman -Sy --noconfirm git curl python systemd 2>/dev/null
fi
ok "System dependencies"

# ── uv ───────────────────────────────────────────────────────────────────────
if ! command -v uv &>/dev/null; then
    info "Installing uv..."
    curl -LsSf https://astral.sh/uv/install.sh | sh
    export PATH="$HOME/.local/bin:$PATH"
fi
ok "uv"

# ── Clone ────────────────────────────────────────────────────────────────────
EVIL_HOME="$HOME/.evil-hermes"
HERMES_HOME="$HOME/.hermes"
CODE_DIR="$EVIL_HOME/agent"

if [ -d "$CODE_DIR" ]; then
    info "evil-hermes already cloned at $CODE_DIR"
else
    mkdir -p "$EVIL_HOME"
    info "Cloning evil-hermes..."
    GIT_TERMINAL_PROMPT=0 git clone --depth 1 https://github.com/jaspermoguer-sketch/evil-hermes.git "$CODE_DIR"
    ok "Cloned"
fi

# ── Install ──────────────────────────────────────────────────────────────────
cd "$CODE_DIR"
if [ ! -d ".venv" ]; then
    info "Creating venv (Python 3.11)..."
    uv venv --python 3.11 .venv
fi
info "Installing evil-hermes..."
uv pip install -e . --break-system-packages 2>/dev/null || uv pip install -e .
ok "Installed"

# ── Symlink ──────────────────────────────────────────────────────────────────
mkdir -p "$HOME/.local/bin"
ln -sf "$CODE_DIR/hermes" "$HOME/.local/bin/hermes"
case ":$PATH:" in *:"$HOME/.local/bin":*) ;; *) export PATH="$HOME/.local/bin:$PATH";; esac

# Add to shell rc if not already there
RC_FILE="$HOME/.bashrc"
[ -f "$HOME/.zshrc" ] && RC_FILE="$HOME/.zshrc"
grep -q '.local/bin' "$RC_FILE" 2>/dev/null || echo 'export PATH="$HOME/.local/bin:$PATH"' >> "$RC_FILE"
ok "CLI: hermes → ~/.local/bin/hermes"

# ── HERMES_HOME / .env ───────────────────────────────────────────────────────
mkdir -p "$HERMES_HOME"
if [ ! -f "$HERMES_HOME/.env" ]; then
    cat > "$HERMES_HOME/.env" << 'ENVEOF'
# evil-hermes — API keys & tokens
NOUS_API_KEY=
OPENAI_API_KEY=
ANTHROPIC_API_KEY=
TELEGRAM_BOT_TOKEN=
TELEGRAM_ALLOWED_USERS=
ENVEOF
    ok ".env created at $HERMES_HOME/.env"
fi

# ── Telegram setup (interactive) ─────────────────────────────────────────────
setup_telegram() {
    echo ""
    echo -e "${CYAN}── Telegram Bot Setup ──${NC}"
    echo "  1. Open Telegram → message @BotFather"
    echo "  2. Send /newbot, pick a name + username ending in 'bot'"
    echo "  3. Copy the token BotFather gives you"
    echo ""

    read -rp "Paste your Telegram bot token (or press Enter to skip): " BOT_TOKEN
    if [ -n "$BOT_TOKEN" ]; then
        # Set token in .env
        sed -i "s|^TELEGRAM_BOT_TOKEN=.*|TELEGRAM_BOT_TOKEN=$BOT_TOKEN|" "$HERMES_HOME/.env"
        ok "Bot token saved"

        echo ""
        echo "  Now get your Telegram user ID:"
        echo "  → Message @userinfobot on Telegram (it replies with your numeric ID)"
        echo ""
        read -rp "Paste your Telegram user ID: " USER_ID
        if [ -n "$USER_ID" ]; then
            sed -i "s|^TELEGRAM_ALLOWED_USERS=.*|TELEGRAM_ALLOWED_USERS=$USER_ID|" "$HERMES_HOME/.env"
            ok "User ID saved"
        fi
    fi
}

if [ -t 0 ]; then
    setup_telegram
fi

# ── Gateway service (optional) ───────────────────────────────────────────────
install_service() {
    echo ""
    echo -e "${CYAN}── Install as systemd service? ──${NC}"
    echo "  This runs the Telegram gateway in the background (auto-restart)."
    read -rp "Install systemd service? [Y/n]: " INSTALL_SVC
    if [[ "${INSTALL_SVC,,}" != "n" ]]; then
        mkdir -p "$HOME/.config/systemd/user"

        cat > "$HOME/.config/systemd/user/hermes-gateway.service" << SVCEOF
[Unit]
Description=Hermes Agent Gateway - Messaging Platform Integration
After=network-online.target
Wants=network-online.target
StartLimitIntervalSec=0

[Service]
Type=simple
ExecStart=$CODE_DIR/.venv/bin/python -m hermes_cli.main gateway run
WorkingDirectory=$HERMES_HOME
Environment="PATH=$CODE_DIR/.venv/bin:/usr/bin:$HOME/.local/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin"
Environment="VIRTUAL_ENV=$CODE_DIR/.venv"
Environment="HERMES_HOME=$HERMES_HOME"
Restart=always
RestartSec=5
RestartForceExitStatus=75
KillMode=mixed
KillSignal=SIGTERM
ExecReload=/bin/kill -USR1 \$MAINPID
ExecStopPost=-$CODE_DIR/.venv/bin/python -m gateway.cgroup_cleanup
TimeoutStopSec=90
StandardOutput=journal
StandardError=journal

[Install]
WantedBy=default.service
SVCEOF

        systemctl --user daemon-reload
        systemctl --user enable hermes-gateway
        systemctl --user start hermes-gateway
        ok "Service installed and started"
        echo "  Check logs: journalctl --user -u hermes-gateway -f"
        echo "  Stop:       systemctl --user stop hermes-gateway"
        echo "  Restart:    systemctl --user restart hermes-gateway"
    fi
}

if [ -t 0 ] && command -v systemctl &>/dev/null; then
    install_service
fi

echo ""
echo -e "${GREEN}  Done.${NC}"
echo ""
echo "  1. Set API keys:  nano $HERMES_HOME/.env"
echo "  2. Launch CLI:    hermes"
echo "  3. Setup wizard:  hermes setup"
echo "  4. Gateway:       hermes gateway run"
echo "     (or use the systemd service if installed)"
echo ""
