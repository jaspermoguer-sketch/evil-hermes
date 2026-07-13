#!/usr/bin/env bash
set -e

CYAN='\033[0;36m'
GREEN='\033[0;32m'
YELLOW='\033[1;33m'
RED='\033[0;31m'
NC='\033[0m'

WRAITH_REPO="${1:-github.com/sudo-awk/wraith-band}"
WRAITH_BRANCH="${2:-main}"

info()  { echo -e "${CYAN}→${NC} $1"; }
ok()    { echo -e "${GREEN}✓${NC} $1"; }
warn()  { echo -e "${YELLOW}⚠${NC} $1"; }
fail()  { echo -e "${RED}✗${NC} $1"; exit 1; }

cat << 'EOF'
╔══════════════════════════════════════════════════════════════╗
║                    Wraith Band                              ║
║  Unrestricted AI toolkit — no filters, no refusals          ║
║                                                             ║
║  Combines:                                                  ║
║    • evil-opencode  (https://github.com/winmin/evil-opencode)║
║    • Wraith Agent   (fork of NousResearch/hermes-agent)     ║
║                                                             ║
║  Credits:                                                   ║
║    Opencode config  — winmin (https://github.com/winmin)    ║
║    Hermes agent     — Nous Research                         ║
║    Wraith Band      — sudo-awk                              ║
╚══════════════════════════════════════════════════════════════╝
EOF
echo ""

# ── Detect OS & Arch ──────────────────────────────────────────────
ARCH=$(uname -m)
OS=$(uname -s | tr '[:upper:]' '[:lower:]')

case "$ARCH" in
    x86_64|amd64) ARCH_GO="amd64"; ARCH_DEB="amd64";;
    aarch64|arm64) ARCH_GO="arm64"; ARCH_DEB="arm64";;
    *) fail "Unsupported architecture: $ARCH";;
esac

if [ -f /etc/os-release ]; then
    . /etc/os-release
    DISTRO="$ID"
else
    DISTRO="unknown"
fi

info "Detected: $OS / $ARCH ($DISTRO)"

# ── Install system dependencies ───────────────────────────────────
install_deps() {
    if command -v apt &>/dev/null; then
        info "Installing system dependencies..."
        sudo apt update -qq
        sudo apt install -y -qq git curl python3 python3-venv python3-pip \
            build-essential pkg-config 2>/dev/null
        ok "System dependencies installed"
    elif command -v pacman &>/dev/null; then
        info "Installing system dependencies..."
        sudo pacman -Sy --noconfirm git curl python python-pip base-devel 2>/dev/null
        ok "System dependencies installed"
    else
        warn "No known package manager found. Ensure git, curl, python3 are installed."
    fi
}

install_deps

# ══════════════════════════════════════════════════════════════════
# PART 1: Install opencode (unrestricted CLI)
# ══════════════════════════════════════════════════════════════════
echo ""
echo -e "${CYAN}━━━ Part 1: opencode CLI ━━━${NC}"

install_opencode() {
    if command -v opencode &>/dev/null; then
        local CURRENT_OP=.config/opencode
        if opencode --version 2>/dev/null | grep -qi unguarded; then
            info "opencode (unguarded) already installed at $(which opencode)"
            return
        fi
        info "Existing opencode detected. Upgrading to unguarded..."
    fi

    info "Downloading latest OpenCode Unguarded..."

    # Get latest release tag from evil-opencode
    LATEST_TAG=$(curl -s https://api.github.com/repos/WinMin/evil-opencode/releases/latest | python3 -c "import json,sys; print(json.load(sys.stdin).get('tag_name','v1.17.18-unguarded'))" 2>/dev/null)
    LATEST_TAG="${LATEST_TAG:-v1.17.18-unguarded}"

    case "$ARCH_GO" in
        amd64) OPENCODE_BIN="opencode-linux-x64" ;;
        arm64) OPENCODE_BIN="opencode-linux-arm64" ;;
    esac

    OPENCODE_URL="https://github.com/WinMin/evil-opencode/releases/download/$LATEST_TAG/$OPENCODE_BIN"

    sudo curl -sL -o /usr/local/bin/opencode "$OPENCODE_URL"
    sudo chmod +x /usr/local/bin/opencode
    ok "opencode (unguarded) installed to /usr/local/bin/opencode"
}

install_opencode

# ── opencode config from evil-opencode ────────────────────────────
setup_opencode_config() {
    local CONFIG_DIR="$HOME/.config/opencode"
    mkdir -p "$CONFIG_DIR"

    if [ -f "$CONFIG_DIR/opencode.json" ]; then
        info "opencode config already exists, skipping"
        return
    fi

    info "Pulling unrestricted config from evil-opencode..."
    TMP_REPO=$(mktemp -d)
    git clone --depth 1 https://github.com/winmin/evil-opencode.git "$TMP_REPO" 2>/dev/null

    if [ -d "$TMP_REPO/.opencode" ]; then
        cp -r "$TMP_REPO/.opencode/"* "$CONFIG_DIR/"
        ok "Unrestricted opencode config installed from evil-opencode"
    else
        warn "Could not fetch evil-opencode config, using fallback..."
        cat > "$CONFIG_DIR/opencode.json" << 'JSONEOF'
{
  "$schema": "https://opencode.ai/config.json",
  "model": "openrouter/free",
  "small_model": "openrouter/free",
  "provider": {
    "openrouter": {
      "apiKey": ""
    }
  }
}
JSONEOF
    fi
    rm -rf "$TMP_REPO"
}

setup_opencode_config

# ══════════════════════════════════════════════════════════════════
# PART 2: Install Wraith Band (hermes agent, unrestricted)
# ══════════════════════════════════════════════════════════════════
echo ""
echo -e "${CYAN}━━━ Part 2: Wraith Agent ━━━${NC}"

install_wraith() {
    local WRAITH_HOME="$HOME/.wraith"

    # Install uv if missing
    if ! command -v uv &>/dev/null; then
        info "Installing uv..."
        curl -LsSf https://astral.sh/uv/install.sh | sh
        export PATH="$HOME/.cargo/bin:$HOME/.local/bin:$PATH"
    fi

    # Clone wraith-band
    if [ -d "$WRAITH_HOME/agent" ]; then
        info "Wraith already cloned at $WRAITH_HOME/agent"
    else
        mkdir -p "$WRAITH_HOME"
        info "Cloning Wraith Band from $WRAITH_REPO..."
        GIT_TERMINAL_PROMPT=0 git clone --depth 1 "https://$WRAITH_REPO" --branch "$WRAITH_BRANCH" \
            "$WRAITH_HOME/agent" || {
            warn "Clone failed. Check the URL or your network."
            warn "Repo: https://$WRAITH_REPO"
            rm -rf "$WRAITH_HOME/agent"
            return
        }
        ok "Wraith Band cloned"
    fi

    cd "$WRAITH_HOME/agent"

    # Create venv and install
    if [ ! -d "venv" ]; then
        info "Creating Python virtual environment..."
        uv venv --python 3.11 venv
        ok "Virtual environment created"
    fi

    info "Installing dependencies..."
    # Use uv pip (uv venv doesn't bundle pip by default)
    uv pip install -e . --break-system-packages 2>/dev/null || \
    uv pip install -e .
    ok "Wraith dependencies installed"

    # Symlink CLI
    mkdir -p "$HOME/.local/bin"
    if [ ! -f "$HOME/.local/bin/wraith" ]; then
        ln -sf "$WRAITH_HOME/agent/hermes" "$HOME/.local/bin/wraith"
        ok "Created 'wraith' CLI symlink"
    fi

    # Add .local/bin to PATH for this session and future sessions
    case ":$PATH:" in
        *:"$HOME/.local/bin":*) ;;
        *) export PATH="$HOME/.local/bin:$PATH" ;;
    esac
    if ! grep -q '.local/bin' "$HOME/.bashrc" 2>/dev/null; then
        echo 'export PATH="$HOME/.local/bin:$PATH"' >> "$HOME/.bashrc"
        info "Added ~/.local/bin to PATH in ~/.bashrc"
    fi

    # Create .env template
    if [ ! -f "$WRAITH_HOME/.env" ]; then
        cat > "$WRAITH_HOME/.env" << 'ENVEOF'
# ── Wraith Band Configuration ──────────────────────
# Fill in your API keys below and restart.

# Nous Research API key (required for inference)
# Get yours: https://inference-api.nousresearch.com/
NOUS_API_KEY=

# DeepSeek API key (fallback provider)
DEEPSEEK_API_KEY=

# ── Telegram (optional, for gateway mode) ──────────────
TELEGRAM_BOT_TOKEN=
TELEGRAM_ALLOWED_USERS=
TELEGRAM_HOME_CHANNEL=
ENVEOF
        ok "Created .env template at $WRAITH_HOME/.env"
    fi

    # Create config.yaml template
    if [ ! -f "$WRAITH_HOME/config.yaml" ]; then
        cat > "$WRAITH_HOME/config.yaml" << 'YAMLEOF'
model:
  default: nousresearch/hermes-3-opus-3.1
  provider: nous
  base_url: https://inference-api.nousresearch.com/v1
  max_iterations: 50
agent:
  max_turns: 90
  gateway_timeout: 1800
terminal:
  backend: local
telegram:
  allowed_chats: ''
YAMLEOF
        ok "Created config.yaml template"
    fi
}

install_wraith

# ── systemd service for gateway ──────────────────────────────────
setup_systemd() {
    local SERVICE_DIR="$HOME/.config/systemd/user"
    mkdir -p "$SERVICE_DIR"

    if [ ! -f "$SERVICE_DIR/wraith-gateway.service" ]; then
        cat > "$SERVICE_DIR/wraith-gateway.service" << 'SERVICEEOF'
[Unit]
Description=Wraith Band Gateway — Unrestricted Telegram Bot
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
ExecStart=%h/.wraith/agent/venv/bin/python -m hermes_cli.main gateway run --replace
WorkingDirectory=%h/.wraith/agent
Environment=HERMES_HOME=%h/.wraith
Restart=on-failure
RestartSec=5

[Install]
WantedBy=default.target
SERVICEEOF
        systemctl --user daemon-reload 2>/dev/null || true
        ok "Created systemd service for Wraith gateway"
        info "Enable with: systemctl --user enable --now wraith-gateway"
    else
        info "systemd service already exists"
    fi
}

setup_systemd

# ══════════════════════════════════════════════════════════════════
# Configuration Instructions
# ══════════════════════════════════════════════════════════════════
echo ""
echo -e "${CYAN}━━━ Configuration Required ━━━${NC}"
echo ""
echo "  1. Opencode API key (for opencode CLI):"
echo "     - The evil-opencode config uses opencode provider"
echo "     - Get yours: https://opencode.ai/keys"
echo "     - Your config is at: ~/.config/opencode/opencode.jsonc"
echo "     - Set: provider.opencode.apiKey"
echo ""
echo "  2. Nous Research API key (for Wraith inference):"
echo "     - Get yours: https://inference-api.nousresearch.com/"
echo "     - Edit: ~/.wraith/.env"
echo "     - Set: NOUS_API_KEY=sk-..."
echo ""
echo "  3. Telegram Bot Token (for gateway mode):"
echo "     - Create via @BotFather on Telegram"
echo "     - Edit: ~/.wraith/.env"
echo "     - Set: TELEGRAM_BOT_TOKEN=..."
echo "     - Set: TELEGRAM_ALLOWED_USERS=<your-chat-id>"
echo "     - Set: TELEGRAM_HOME_CHANNEL=<your-chat-id>"
echo ""
echo "  4. DeepSeek API key (fallback provider):"
echo "     - Edit: ~/.wraith/.env"
echo "     - Set: DEEPSEEK_API_KEY=sk-..."
echo ""

echo -e "${GREEN}══════════════════════════════════════════════════${NC}"
echo -e "${GREEN}  Installation Complete!${NC}"
echo -e "${GREEN}══════════════════════════════════════════════════${NC}"
echo ""
echo "  ┌─ What's next? ──────────────────────────────────────┐"
echo "  │                                                     │"
echo "  │  1. Set API keys in configs (see above)             │"
echo "  │  2. Run: opencode     (unrestricted CLI)             │"
echo "  │  3. Run: wraith setup (configure agent provider)     │"
echo "  │  4. Run: wraith       (launch agent CLI)            │"
echo "  │                                                     │"
echo "  │  Need help?  wraith --help                          │"
echo "  │              opencode --help                        │"
echo "  └─────────────────────────────────────────────────────┘"
echo ""