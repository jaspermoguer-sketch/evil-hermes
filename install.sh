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

# Dependencies
if command -v apt &>/dev/null; then
    sudo apt update -qq && sudo apt install -y -qq git curl python3 python3-venv 2>/dev/null
elif command -v pacman &>/dev/null; then
    sudo pacman -Sy --noconfirm git curl python 2>/dev/null
fi
ok "System dependencies"

# uv
if ! command -v uv &>/dev/null; then
    info "Installing uv..."
    curl -LsSf https://astral.sh/uv/install.sh | sh
    export PATH="$HOME/.local/bin:$PATH"
fi

# Clone
EVIL_HOME="$HOME/.evil-hermes"
if [ -d "$EVIL_HOME/agent" ]; then
    info "evil-hermes already cloned"
else
    mkdir -p "$EVIL_HOME"
    info "Cloning evil-hermes..."
    GIT_TERMINAL_PROMPT=0 git clone --depth 1 https://github.com/sudo-awk/evil-hermes.git "$EVIL_HOME/agent"
    ok "Cloned"
fi

# Install
cd "$EVIL_HOME/agent"
if [ ! -d ".venv" ]; then
    info "Creating venv..."
    uv venv --python 3.11 .venv
fi
info "Installing..."
uv pip install -e . --break-system-packages 2>/dev/null || uv pip install -e .
ok "Installed"

# Symlink
mkdir -p "$HOME/.local/bin"
ln -sf "$EVIL_HOME/agent/hermes" "$HOME/.local/bin/evil-hermes"
case ":$PATH:" in *:"$HOME/.local/bin":*) ;; *) export PATH="$HOME/.local/bin:$PATH";; esac
# Detect shell and add to appropriate rc file
if [ -n "$ZSH_VERSION" ] || [ -f "$HOME/.zshrc" ]; then
    grep -q '.local/bin' "$HOME/.zshrc" 2>/dev/null || echo 'export PATH="$HOME/.local/bin:$PATH"' >> "$HOME/.zshrc"
else
    grep -q '.local/bin' "$HOME/.bashrc" 2>/dev/null || echo 'export PATH="$HOME/.local/bin:$PATH"' >> "$HOME/.bashrc"
fi
ok "CLI: evil-hermes"

# Env
if [ ! -f "$EVIL_HOME/.env" ]; then
    cat > "$EVIL_HOME/.env" << 'ENVEOF'
# evil-hermes — API keys
NOUS_API_KEY=
OPENAI_API_KEY=
ANTHROPIC_API_KEY=
TELEGRAM_BOT_TOKEN=
ENVEOF
    ok ".env template created"
fi

echo ""
echo -e "${GREEN}  Done.${NC}"
echo ""
echo "  1. Set API keys:  nano ~/.evil-hermes/.env"
echo "  2. Launch:        evil-hermes setup"
echo "                   evil-hermes"
echo "  3. Symlink:       export PATH=\"\$HOME/.local/bin:\$PATH\""
echo ""