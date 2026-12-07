#!/bin/bash
set -euo pipefail

DOTFILES_DIR="$(cd "$(dirname "$0")" && pwd)"
cd "$DOTFILES_DIR"

OS="$(uname -s)"  # Darwin or Linux

# ---------------------------------------------------------------------------
# 1. Install CLI tools
# ---------------------------------------------------------------------------
echo "=== Installing CLI tools ==="
bash "$DOTFILES_DIR/install-tools.sh"

# ---------------------------------------------------------------------------
# 2. Oh My Zsh (must be installed before symlinking .zshrc)
# ---------------------------------------------------------------------------
echo ""
echo "=== Setting up Oh My Zsh ==="
if [[ -d "$HOME/.oh-my-zsh" ]]; then
    echo "  Oh My Zsh already installed."
else
    echo "  Installing Oh My Zsh ..."
    sh -c "$(curl -fsSL https://raw.githubusercontent.com/ohmyzsh/ohmyzsh/master/tools/install.sh)" "" --unattended
fi

# ---------------------------------------------------------------------------
# 3. Symlink dotfiles to $HOME
# ---------------------------------------------------------------------------
echo ""
echo "=== Deploying dotfiles ==="
for file in .[^.]*; do
    # Skip directories and special entries
    [[ -d "$file" ]] && continue
    if [[ "$file" != ".gitignore" ]]; then
        target="$HOME/$file"
        source="$DOTFILES_DIR/$file"
        # Remove existing file/symlink so ln doesn't fail
        [[ -e "$target" || -L "$target" ]] && rm -f "$target"
        ln -s "$source" "$target"
        echo "  linked $file -> $source"
    fi
done

# ---------------------------------------------------------------------------
# 4. Neovim: migrate to init.lua + lazy.nvim
# ---------------------------------------------------------------------------
echo ""
echo "=== Setting up Neovim ==="
mkdir -p ~/.config/nvim

# Remove old init.vim if present (replaced by init.lua)
if [[ -f ~/.config/nvim/init.vim && ! -L ~/.config/nvim/init.vim ]]; then
    echo "  removing old init.vim"
    rm ~/.config/nvim/init.vim
fi

# Symlink init.lua
target="$HOME/.config/nvim/init.lua"
source="$DOTFILES_DIR/.config/nvim/init.lua"
[[ -e "$target" || -L "$target" ]] && rm -f "$target"
ln -s "$source" "$target"
echo "  linked init.lua -> $source"

# Bootstrap lazy.nvim if not already installed
LAZY_DIR="${XDG_DATA_HOME:-$HOME/.local/share}/nvim/lazy/lazy.nvim"
if [[ ! -d "$LAZY_DIR" ]]; then
    echo "  bootstrapping lazy.nvim ..."
    git clone --filter=blob:none https://github.com/folke/lazy.nvim.git --branch=stable "$LAZY_DIR"
fi

# ---------------------------------------------------------------------------
# 5. htop config
# ---------------------------------------------------------------------------
echo ""
echo "=== Setting up htop ==="
mkdir -p ~/.config/htop
target="$HOME/.config/htop/htoprc"
source="$DOTFILES_DIR/.config/htop/htoprc"
[[ -e "$target" || -L "$target" ]] && rm -f "$target"
ln -s "$source" "$target"
echo "  linked htoprc -> $source"

# ---------------------------------------------------------------------------
# 6. Claude Code global instructions
# ---------------------------------------------------------------------------
echo ""
echo "=== Setting up Claude Code ==="
mkdir -p ~/.claude
target="$HOME/.claude/CLAUDE.md"
source="$DOTFILES_DIR/.claude/CLAUDE.md"
[[ -e "$target" || -L "$target" ]] && rm -f "$target"
ln -s "$source" "$target"
echo "  linked CLAUDE.md -> $source"

# ---------------------------------------------------------------------------
# 6a. Rex terminal multiplexer config (key bindings migrated from .tmux.conf)
# ---------------------------------------------------------------------------
echo ""
echo "=== Setting up Rex ==="
mkdir -p ~/.config/rex
target="$HOME/.config/rex/init.lua"
source="$DOTFILES_DIR/.config/rex/init.lua"
[[ -e "$target" || -L "$target" ]] && rm -f "$target"
ln -s "$source" "$target"
echo "  linked rex/init.lua -> $source"
# icat: show PNGs, PDFs and SVGs inline in Rex panes (kitty graphics protocol), on every machine.
mkdir -p ~/.local/bin
ln -sf "$DOTFILES_DIR/bin/icat" ~/.local/bin/icat
echo "  linked icat -> $DOTFILES_DIR/bin/icat"

# ---------------------------------------------------------------------------
# 6b. Partner-data guard (macOS): client work goes only to that client's Vertex
# ---------------------------------------------------------------------------
# On the laptop, claude/codex normally reach Anthropic and OpenAI directly. The
# wrappers in .zshrc.darwin route them to the client's Vertex project inside
# Gilead/Incyte directories, and client-guard (a PreToolUse hook) blocks any
# session that isn't on that project from touching the client's repos or VMs.
# The VMs need none of this: they're Vertex-only.
if [[ "$OS" == "Darwin" ]]; then
    echo ""
    echo "=== Setting up partner-data guard ==="
    mkdir -p ~/.local/bin
    ln -sf "$DOTFILES_DIR/bin/client-guard" ~/.local/bin/client-guard
    echo "  linked client-guard -> $DOTFILES_DIR/bin/client-guard"
    mkdir -p ~/.codex-vertex
    if [[ ! -e ~/.codex-vertex/config.toml ]]; then
        cp "$DOTFILES_DIR/codex-vertex/config.toml" ~/.codex-vertex/config.toml
        echo "  seeded ~/.codex-vertex/config.toml (Codex on Vertex AI)"
    fi
    if command -v rex >/dev/null; then
        CODEX_HOME="$HOME/.codex-vertex" rex skill setup --agent codex >/dev/null && \
            echo "  installed Rex skill and hook into ~/.codex-vertex"
    fi
    ~/.local/bin/client-guard --install-hooks | sed 's/^/  /'
fi

# ---------------------------------------------------------------------------
# 7. Persistent SSH agent (Linux only — macOS has a built-in agent via launchd)
# ---------------------------------------------------------------------------
if [[ "$OS" == "Linux" ]]; then
    echo ""
    echo "=== Setting up SSH agent service (systemd) ==="
    mkdir -p ~/.config/systemd/user
    target="$HOME/.config/systemd/user/ssh-agent.service"
    source="$DOTFILES_DIR/.config/systemd/user/ssh-agent.service"
    [[ -e "$target" || -L "$target" ]] && rm -f "$target"
    ln -s "$source" "$target"
    echo "  linked ssh-agent.service -> $source"
    systemctl --user daemon-reload
    systemctl --user enable ssh-agent.service
    if systemctl --user is-active --quiet ssh-agent.service; then
        echo "  ssh-agent already running."
    else
        systemctl --user start ssh-agent.service
        echo "  ssh-agent started."
    fi
else
    echo ""
    echo "=== SSH agent ==="
    echo "  macOS: using built-in SSH agent (launchd). Skipping systemd setup."
fi

# ---------------------------------------------------------------------------
# 7. TPM (Tmux Plugin Manager)
# ---------------------------------------------------------------------------
echo ""
echo "=== Setting up TPM ==="
TPM_DIR="$HOME/.tmux/plugins/tpm"
if [[ ! -d "$TPM_DIR" ]]; then
    echo "  cloning TPM ..."
    git clone https://github.com/tmux-plugins/tpm "$TPM_DIR"
else
    echo "  TPM already installed."
fi

# ---------------------------------------------------------------------------
# 8. Git config
# ---------------------------------------------------------------------------
echo ""
echo "=== Configuring git ==="
# Machine-local settings live in an untracked file that .gitconfig [include]s,
# so per-OS paths never dirty the tracked .gitconfig (a symlink into the repo).
LOCAL_GITCONFIG="$HOME/.gitconfig.local"

# Direct egress — ensure no proxy lingers anywhere
git config --global --unset-all http.proxy 2>/dev/null || true
git config --file "$LOCAL_GITCONFIG" --unset-all http.proxy 2>/dev/null || true
echo "  cleared http.proxy"

# Credential helper — use gh wherever it is
GH_PATH="$(command -v gh 2>/dev/null || true)"
if [[ -n "$GH_PATH" ]]; then
    # --replace-all collapses any prior values (possibly multiple, from earlier
    # runs) to a single empty entry that resets the helper chain, then append gh.
    git config --file "$LOCAL_GITCONFIG" --replace-all 'credential.https://github.com.helper' ""
    git config --file "$LOCAL_GITCONFIG" --add 'credential.https://github.com.helper' "!${GH_PATH} auth git-credential"
    echo "  set credential helper to $GH_PATH"
fi

# ---------------------------------------------------------------------------
# 9. Codex -> Vertex AI (Linux VMs; uses the VM's gcloud project + ADC)
# ---------------------------------------------------------------------------
# ~/.codex/config.toml is rewritten by codex itself (plugins, trusted dirs), so
# it isn't symlinked; just make sure the gcp provider block sits at its top.
if [[ "$OS" == "Linux" ]]; then
    echo ""
    echo "=== Configuring Codex for Vertex AI ==="
    CODEX_CONFIG="$HOME/.codex/config.toml"
    GCP_PROJECT="$(gcloud config get project 2>/dev/null || true)"
    mkdir -p "$(dirname "$CODEX_CONFIG")"
    touch "$CODEX_CONFIG"
    if grep -q '^model_provider' "$CODEX_CONFIG"; then
        echo "  model_provider already set in $CODEX_CONFIG, leaving it."
    elif [[ -z "$GCP_PROJECT" ]]; then
        echo "  no gcloud project configured; skipping."
    else
        printf 'model = "gpt-6.2-astra"\nmodel_provider = "gcp"\nmodel_reasoning_effort = "high"\n\n[model_providers.gcp]\nproject_id = "%s"\nlocation = "global"\n\n' "$GCP_PROJECT" \
            | cat - "$CODEX_CONFIG" > "$CODEX_CONFIG.new"
        mv "$CODEX_CONFIG.new" "$CODEX_CONFIG"
        echo "  set gcp provider (project $GCP_PROJECT) in $CODEX_CONFIG"
    fi
fi

# ---------------------------------------------------------------------------
# Done
# ---------------------------------------------------------------------------
echo ""
echo "=== Deploy complete ==="
echo ""
echo "Next steps:"
echo "  1. tmux source ~/.tmux.conf       (reload tmux config)"
echo "  2. prefix + I                      (install TPM plugins)"
echo "  3. nvim                            (lazy.nvim auto-installs plugins)"
echo "  4. :checkhealth                    (verify neovim setup)"
if [[ "$OS" == "Darwin" ]]; then
    echo "  5. ssh-add --apple-use-keychain ~/.ssh/id_ed25519  (add key to macOS keychain)"
else
    echo "  5. ssh-keygen -t ed25519 && ssh-add ~/.ssh/id_ed25519  (generate key, add to agent)"
fi
echo "  6. Add public key to GitHub: Settings > SSH keys"
