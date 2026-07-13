#!/usr/bin/env bash
set -e
CYAN='\033[0;36m'
GREEN='\033[0;32m'
NC='\033[0m'

REPO="${1:-github.com/your-username/hermes-agent}"
BRANCH="${2:-main}"

echo -e "${CYAN}═══ Hermes Agent Installer ═══${NC}"
echo ""

# Detect python
if command -v python3 &>/dev/null; then
    PYTHON=python3
elif command -v python &>/dev/null; then
    PYTHON=python
else
    echo "ERROR: Python 3.11+ required"
    exit 1
fi

# Install uv if missing
if ! command -v uv &>/dev/null; then
    echo -e "${CYAN}→${NC} Installing uv..."
    curl -LsSf https://astral.sh/uv/install.sh | sh
    export PATH="$HOME/.cargo/bin:$HOME/.local/bin:$PATH"
fi

# Clone if not already present
if [ ! -d "hermes-agent" ]; then
    echo -e "${CYAN}→${NC} Cloning $REPO..."
    git clone --depth 1 "https://$REPO" --branch "$BRANCH"
    cd hermes-agent
else
    cd hermes-agent
    echo -e "${CYAN}→${NC} Using existing hermes-agent directory"
fi

echo -e "${CYAN}→${NC} Creating venv and installing dependencies..."
uv venv --python 3.11
uv pip install --strict -e .

echo -e "${CYAN}→${NC} Installing CLI symlink..."
mkdir -p "$HOME/.local/bin"
ln -sf "$(pwd)/hermes" "$HOME/.local/bin/hermes"

echo ""
echo -e "${GREEN}✓ Hermes Agent installed!${NC}"
echo ""
echo "   Run 'hermes' to start, or add to your PATH:"
echo "   export PATH=\"\$HOME/.local/bin:\$PATH\""
echo ""
echo "   Quick start:"
echo "   hermes setup          # configure API keys"
echo "   hermes                # launch interactive CLI"
echo ""
