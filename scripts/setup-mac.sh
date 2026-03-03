#!/bin/bash
# opengorby — Fresh Mac Mini setup for web3 development + OpenClaw
# Run this on a clean macOS install. It's idempotent (safe to re-run).
set -e

echo "🦍 opengorby — Mac setup for web3 dev + OpenClaw"
echo "================================================="
echo ""

# ── Xcode CLI Tools ──
if ! xcode-select -p &>/dev/null; then
  echo "📦 Installing Xcode Command Line Tools..."
  xcode-select --install
  echo "⏳ Wait for Xcode tools to finish installing, then re-run this script."
  exit 0
fi
echo "✅ Xcode CLI Tools"

# ── Homebrew ──
if ! command -v brew &>/dev/null; then
  echo "🍺 Installing Homebrew..."
  /bin/bash -c "$(curl -fsSL https://raw.githubusercontent.com/Homebrew/install/HEAD/install.sh)"
  # Add to PATH for Apple Silicon
  echo 'eval "$(/opt/homebrew/bin/brew shellenv)"' >> ~/.zprofile
  eval "$(/opt/homebrew/bin/brew shellenv)"
fi
echo "✅ Homebrew"

# ── Core CLI Tools ──
echo ""
echo "📦 Installing core CLI tools..."
BREW_FORMULAS=(
  # Essentials
  git gh node python3 pipx
  # Better CLI defaults
  bat eza fd ripgrep fzf jq yq htop tldr tree tmux
  # Dev tools
  shellcheck shfmt sd watch wget parallel
  # Git enhancements
  git-delta difftastic
  # Media
  ffmpeg
  # Voice (speech-to-text)
  whisper-cpp
  # Calendar
  ical-buddy
)

for formula in "${BREW_FORMULAS[@]}"; do
  if brew list "$formula" &>/dev/null; then
    echo "  ✅ $formula (installed)"
  else
    echo "  📦 $formula..."
    brew install "$formula" 2>/dev/null || echo "  ⚠️  $formula failed (may need manual install)"
  fi
done

# ── Python package manager ──
echo ""
echo "📦 Setting up Python tools..."
pipx ensurepath 2>/dev/null || true
if ! command -v uv &>/dev/null; then
  brew install uv
fi
echo "✅ Python (pipx + uv)"

# ── Node.js global prefix ──
echo ""
echo "📦 Setting up npm global directory..."
mkdir -p ~/.npm-global
npm config set prefix ~/.npm-global
if ! grep -q 'npm-global' ~/.zshrc 2>/dev/null; then
  echo 'export PATH="$HOME/.npm-global/bin:$PATH"' >> ~/.zshrc
fi
export PATH="$HOME/.npm-global/bin:$PATH"
echo "✅ npm global → ~/.npm-global"

# ── Foundry (Solidity toolkit) ──
echo ""
if ! command -v forge &>/dev/null; then
  echo "⚒️  Installing Foundry (forge, cast, anvil, chisel)..."
  curl -L https://foundry.paradigm.xyz | bash
  source ~/.zshrc 2>/dev/null || true
  ~/.foundry/bin/foundryup
else
  echo "✅ Foundry ($(forge --version 2>/dev/null | head -1))"
fi

# ── Slither (Solidity static analysis) ──
echo ""
if ! command -v slither &>/dev/null; then
  echo "🔍 Installing Slither..."
  pipx install slither-analyzer
else
  echo "✅ Slither ($(slither --version 2>/dev/null))"
fi

# ── Echidna (fuzzer) ──
echo ""
if brew list echidna &>/dev/null; then
  echo "✅ Echidna (installed)"
else
  echo "🦔 Installing Echidna..."
  brew install echidna || echo "⚠️  Echidna failed — install manually: brew install echidna"
fi

# ── Scrapling (stealth web scraper) ──
echo ""
if pipx list --short 2>/dev/null | grep -q scrapling; then
  echo "✅ Scrapling (installed)"
else
  echo "🕷️  Installing Scrapling..."
  pipx install 'scrapling[all]'
  # Install Playwright browsers
  PIPX_VENV="$HOME/.local/pipx/venvs/scrapling"
  if [ -d "$PIPX_VENV" ]; then
    "$PIPX_VENV/bin/python" -m playwright install chromium 2>/dev/null || true
  fi
fi

# ── NPM Global Tools ──
echo ""
echo "📦 Installing npm global tools..."
NPM_GLOBALS=(
  walkie-sh        # P2P agent messaging
  mcporter         # MCP server manager
)

for pkg in "${NPM_GLOBALS[@]}"; do
  if [ -d "$HOME/.npm-global/lib/node_modules/$pkg" ] || [ -d "$HOME/.npm-global/lib/node_modules/$(echo $pkg | cut -d@ -f1)" ]; then
    echo "  ✅ $pkg (installed)"
  else
    echo "  📦 $pkg..."
    npm install -g "$pkg" 2>/dev/null || echo "  ⚠️  $pkg failed"
  fi
done

# ── Whisper model ──
echo ""
echo "🎤 Downloading Whisper speech-to-text model..."
mkdir -p ~/.cache/whisper
if [ -f ~/.cache/whisper/ggml-base.en.bin ]; then
  echo "✅ Whisper model (exists)"
else
  curl -L -o ~/.cache/whisper/ggml-base.en.bin \
    https://huggingface.co/ggerganov/whisper.cpp/resolve/main/ggml-base.en.bin
  echo "✅ Whisper model downloaded"
fi

# ── Git config suggestions ──
echo ""
echo "📝 Git config recommendations (run manually if desired):"
echo "  git config --global user.name 'Your Name'"
echo "  git config --global user.email 'you@example.com'"
echo "  git config --global core.pager delta"
echo "  git config --global interactive.diffFilter 'delta --color-only'"
echo "  git config --global delta.navigate true"
echo "  git config --global delta.dark true"
echo "  gh auth login  # Authenticate with GitHub"

# ── Shell enhancements ──
echo ""
echo "🐚 Shell enhancement suggestions:"
echo "  # Add to ~/.zshrc for better defaults:"
echo "  alias ls='eza --icons'"
echo "  alias ll='eza -la --icons --git'"
echo "  alias cat='bat --paging=never'"
echo "  alias find='fd'"
echo "  alias grep='rg'"
echo "  # fzf key bindings"
if [ -f /opt/homebrew/opt/fzf/install ]; then
  echo "  Run: /opt/homebrew/opt/fzf/install"
fi

echo ""
echo "================================================="
echo "🦍 Mac setup complete!"
echo ""
echo "Installed:"
echo "  ⚒️  Foundry (forge, cast, anvil, chisel) — Solidity toolkit"
echo "  🔍 Slither — Static analysis for Solidity"
echo "  🦔 Echidna — Property-based fuzzer"
echo "  🕷️  Scrapling — Stealth web scraper"
echo "  🎤 Whisper — Local speech-to-text"
echo "  📡 Walkie — P2P agent messaging"
echo "  🔧 CLI tools — bat, eza, fd, rg, fzf, jq, yq, delta, tmux, etc."
echo ""
echo "Next: Run 'bash scripts/install.sh' from your workspace to install skills + memory system."
