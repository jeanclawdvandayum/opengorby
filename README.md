# opengorby 🦍

**OpenClaw enhancement pack for web3 development — 67 skills, full Mac setup, memory system, and tools.**

Designed for a fresh Mac Mini. Two scripts: one sets up the machine, one sets up the agent.

## Quick Start

```bash
# 1. Clone
git clone https://github.com/jeanclawdvandayum/opengorby.git /tmp/opengorby

# 2. Set up the Mac (Homebrew, Foundry, Slither, CLI tools, etc.)
bash /tmp/opengorby/scripts/setup-mac.sh

# 3. Install skills + memory system into your workspace
cd ~/your-workspace
bash /tmp/opengorby/scripts/install.sh
```

## What's In Here

| Directory | Contents |
|-----------|----------|
| `scripts/` | `setup-mac.sh` (machine setup), `install.sh` (agent setup), `install-scrapling.sh` |
| `skills/` | 67 skills — web3, security, UI, dev languages, workflow, documents |
| `system/` | Memory system — knowledge graph, meta-learning, vault commands, behavioral patterns |
| `tools/` | Tool guides + prompt injection scanner |
| `reference/` | Alchemix V3 mechanics reference |

## Machine Setup (`setup-mac.sh`)

Installs everything a web3 dev needs on a fresh Mac:

### ⚒️ Web3 Toolchain
| Tool | What |
|------|------|
| **Foundry** | `forge`, `cast`, `anvil`, `chisel` — Solidity dev, testing, deployment |
| **Slither** | Static analysis for Solidity contracts |
| **Echidna** | Property-based fuzzer for smart contracts |

### 🔧 CLI Essentials
| Tool | Replaces | Why |
|------|----------|-----|
| `bat` | `cat` | Syntax highlighting, line numbers |
| `eza` | `ls` | Icons, git status, tree view |
| `fd` | `find` | 5x faster, sane defaults |
| `ripgrep` (`rg`) | `grep` | 10x faster, respects .gitignore |
| `fzf` | — | Fuzzy finder for everything |
| `jq` / `yq` | — | JSON/YAML processing |
| `delta` | `diff` | Beautiful git diffs |
| `htop` | `top` | Better process viewer |
| `tldr` | `man` | Practical command examples |
| `tmux` | — | Terminal multiplexer |
| `sd` | `sed` | Simpler find & replace |
| `shellcheck` | — | Shell script linter |
| `tree` | — | Directory visualization |

### 🛠️ Dev Infrastructure
| Tool | What |
|------|------|
| `git` + `gh` | Git + GitHub CLI |
| `node` + `npm` | JavaScript runtime |
| `python3` + `pipx` + `uv` | Python with isolated package management |
| `ffmpeg` | Audio/video processing |
| `whisper-cpp` | Local speech-to-text (offline) |
| `ical-buddy` | macOS calendar from CLI |
| `walkie` | P2P encrypted agent messaging |
| `scrapling` | Stealth web scraper (Cloudflare bypass) |

## Skills (67)

### 🔐 Security & Auditing (13)
`audit-context-building` · `audit-prep-assistant` · `audit-report-format` · `code-reviewer` · `code-maturity-assessor` · `differential-review` · `entry-point-analyzer` · `formal-verification` · `guidelines-advisor` · `security-reviewer` · `smart-contract-defense` · `smart-contract-fuzzing` · `property-based-testing`

### ⛓️ Web3 / Ethereum (9)
`alchemix-v3-expert` · `ethskills-addresses` · `ethskills-building-blocks` · `ethskills-gas` · `ethskills-l2s` · `ethskills-standards` · `ethskills-tools` · `ethskills-wallets` · `ethskills-orchestration`

### 🧪 Testing (3)
`test-driven-development` · `test-master` · `evm-security-foundations`

### 🎨 UI Design Frameworks (10)
`western-ui` · `retro-ui` · `folio-ui` · `ascii-type` · `voxel-type` · `synth-ui` · `specimen-ui` · `graffiti-ui` · `blueprint-ui` · `monochrome-ui`

### 📊 Visual Content (4)
`frontend-slides` · `visual-explainer` · `latex-style` · `ui-designer`

### 📄 Document Generation (3)
`docx` · `pptx` · `xlsx`

### 💻 Development (7)
`react-expert` · `typescript-pro` · `javascript-pro` · `nextjs-developer` · `python-pro` · `golang-pro` · `rust-engineer`

### 🏗️ Architecture & Workflow (11)
`api-designer` · `architecture-designer` · `devops-engineer` · `feature-forge` · `code-documenter` · `code-simplifier` · `debugging-wizard` · `git-hygiene` · `writing-plans` · `executing-plans` · `finishing-a-development-branch`

### 🧠 Thinking & Utilities (7)
`brainstorming` · `chain-of-thought` · `prompt-engineer` · `kanban-ai` · `article-extractor` · `skill-checker` · `self-improving-agent`

## Memory System

Same knowledge graph system as the rest of the team. See `system/` directory.

| File | Purpose |
|------|---------|
| `AGENTS.md` | Session startup, behavioral rules, sub-agent gates |
| `COMMANDS.md` | 18 vault commands (`/today`, `/map`, `/graduate`, etc.) |
| `HEARTBEAT.md` | Periodic check-in checklist |
| `CONFIG-GUIDE.md` | Heartbeat + cron setup guide |
| `LESSONS.md` / `HOLDS.md` / `FRICTION.md` / `PREDICTIONS.md` | Meta-learning |

## Tools

| Tool | What | Install |
|------|------|---------|
| **Scrapling** | Three-tier web scraper | `bash scripts/install-scrapling.sh` |
| **beautiful-mermaid** | ASCII/SVG diagrams | `npm install beautiful-mermaid tsx` |
| **Whisper CLI** | Local speech-to-text | Included in `setup-mac.sh` |
| **Paper Design Shaders** | 23 canvas effects | `npm install @paper-design/shaders` |
| **here.now** | Instant static hosting | API-based, see `tools/here-now.md` |
| **Prompt Injection Scanner** | Detect injection attacks | `tools/security/scan-injection.py` |

## After Install

1. Run `setup-mac.sh` (machine tools)
2. Run `install.sh` from workspace (skills + memory)
3. Create `SOUL.md` (agent identity)
4. Create `USER.md` (about you)
5. `openclaw gateway restart`
6. Optional: `gh auth login` for GitHub integration
7. Optional: Set up heartbeat in config (see `CONFIG-GUIDE.md`)

## License

Skills shared freely. Alchemix-specific content for team use.
