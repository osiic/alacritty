#!/usr/bin/env bash
# Cross-platform installer for Alacritty + Catppuccin + JetBrainsMono Nerd Font.
# Usage:
#   curl -fsSL https://raw.githubusercontent.com/osiic/alacritty/main/install.sh | bash
#   curl -fsSL https://raw.githubusercontent.com/osiic/alacritty/main/install.sh | bash -s -- --config-only

set -euo pipefail

REPO_URL="${ALACRITTY_REPO_URL:-https://github.com/osiic/alacritty.git}"
CONFIG_DIR="${XDG_CONFIG_HOME:-$HOME/.config}/alacritty"
NERD_FONT_URL="https://github.com/ryanoasis/nerd-fonts/releases/latest/download/JetBrainsMono.tar.xz"
CONFIG_ONLY=false

for arg in "$@"; do
  case "$arg" in
    --config-only) CONFIG_ONLY=true ;;
    -h|--help)
      cat <<'EOF'
Usage: install.sh [OPTIONS]

Options:
  --config-only   Only deploy config to ~/.config/alacritty (skip package/font install)
  -h, --help      Show this help message
EOF
      exit 0
      ;;
    *)
      echo "Unknown option: $arg" >&2
      exit 1
      ;;
  esac
done

log()  { printf '\033[1;34m==>\033[0m %s\n' "$*"; }
ok()   { printf '\033[1;32m[ok]\033[0m %s\n' "$*"; }
warn() { printf '\033[1;33m[warn]\033[0m %s\n' "$*" >&2; }
err()  { printf '\033[1;31m[error]\033[0m %s\n' "$*" >&2; }

run_priv() {
  if [ "$(id -u)" -eq 0 ]; then
    "$@"
  elif command -v sudo >/dev/null 2>&1; then
    sudo "$@"
  elif command -v doas >/dev/null 2>&1; then
    doas "$@"
  else
    err "Root privileges required for: $*"
    return 1
  fi
}

detect_platform() {
  if [ -n "${TERMUX_VERSION:-}" ] || [ -d "/data/data/com.termux/files/usr" ]; then
    echo "termux"
    return
  fi

  case "$(uname -s)" in
    Darwin) echo "macos"; return ;;
    Linux) ;;
    *) echo "unknown"; return ;;
  esac

  if [ -r /etc/os-release ]; then
    # shellcheck disable=SC1091
    . /etc/os-release
    local ids="${ID:-} ${ID_LIKE:-}"
    case " $ids " in
      *" arch "*|*" manjaro "*|*" endeavouros "*|*" cachyos "*) echo "arch"; return ;;
      *" ubuntu "*|*" debian "*|*" pop "*|*" linuxmint "*)      echo "debian"; return ;;
      *" fedora "*|*" rhel "*|*" rocky "*|*" alma "*)           echo "fedora"; return ;;
      *" opensuse "*|*" suse "*)                                echo "opensuse"; return ;;
      *" void "*)                                               echo "void"; return ;;
      *" alpine "*)                                             echo "alpine"; return ;;
      *" nixos "*)                                              echo "nixos"; return ;;
    esac
  fi

  echo "linux-unknown"
}

install_packages() {
  local platform="$1"
  log "Detected platform: $platform"

  case "$platform" in
    arch)
      run_priv pacman -S --needed --noconfirm alacritty git curl ttf-jetbrains-mono-nerd
      ;;
    debian)
      run_priv apt-get update
      run_priv apt-get install -y git curl xz-utils fontconfig
      if ! run_priv apt-get install -y alacritty; then
        if command -v snap >/dev/null 2>&1; then
          warn "apt failed to install alacritty; falling back to snap..."
          run_priv snap install alacritty --classic
        else
          err "Could not install alacritty via apt. Install alacritty manually (e.g. cargo/snap) and re-run."
          return 1
        fi
      fi
      ;;
    fedora)
      run_priv dnf install -y git curl xz fontconfig alacritty
      ;;
    opensuse)
      run_priv zypper --non-interactive install git curl xz fontconfig alacritty
      ;;
    void)
      run_priv xbps-install -Sy git curl xz fontconfig alacritty
      ;;
    alpine)
      run_priv apk add --no-cache git curl xz fontconfig alacritty
      ;;
    termux)
      pkg update -y
      pkg install -y x11-repo
      pkg install -y git curl tar xz-utils fontconfig alacritty
      ;;
    macos)
      if ! command -v brew >/dev/null 2>&1; then
        err "Homebrew is required on macOS: https://brew.sh"
        return 1
      fi
      brew install --cask alacritty font-jetbrains-mono-nerd-font
      ;;
    nixos)
      warn "NixOS detected: add pkgs.alacritty and pkgs.nerd-fonts.jetbrains-mono to your Nix config."
      ;;
    *)
      warn "Unsupported/unknown distro; skipping package install. Ensure git, curl, and alacritty are installed."
      ;;
  esac
}

install_nerd_font() {
  local platform="$1"

  if [ "$platform" = "macos" ] && ls "$HOME/Library/Fonts"/JetBrainsMono*NerdFont* >/dev/null 2>&1; then
    ok "JetBrainsMono Nerd Font already installed."
    return
  fi

  if command -v fc-list >/dev/null 2>&1 && fc-list : family | grep -qi "JetBrainsMono Nerd Font"; then
    ok "JetBrainsMono Nerd Font already installed."
    return
  fi

  local font_dir tmp_archive
  if [ "$platform" = "macos" ]; then
    font_dir="$HOME/Library/Fonts/JetBrainsMonoNerdFont"
  else
    font_dir="${XDG_DATA_HOME:-$HOME/.local/share}/fonts/JetBrainsMonoNerdFont"
  fi

  log "Downloading JetBrainsMono Nerd Font..."
  mkdir -p "$font_dir"
  tmp_archive="$(mktemp -t jetbrains-nf.XXXXXX.tar.xz)"
  trap 'rm -f "$tmp_archive"' RETURN

  curl -fsSL "$NERD_FONT_URL" -o "$tmp_archive"
  tar -xf "$tmp_archive" -C "$font_dir"

  if command -v fc-cache >/dev/null 2>&1; then
    fc-cache -f "$font_dir" >/dev/null 2>&1 || fc-cache -f
  fi
  ok "JetBrainsMono Nerd Font installed to $font_dir"
}

setup_config() {
  if ! command -v git >/dev/null 2>&1; then
    err "git is required to clone $REPO_URL"
    exit 1
  fi

  mkdir -p "$(dirname "$CONFIG_DIR")"

  if [ -d "$CONFIG_DIR/.git" ] && git -C "$CONFIG_DIR" remote get-url origin 2>/dev/null | grep -q "osiic/alacritty"; then
    log "Existing repo found at $CONFIG_DIR; pulling latest changes..."
    if [ -z "$(git -C "$CONFIG_DIR" status --porcelain)" ]; then
      git -C "$CONFIG_DIR" pull --ff-only
    else
      warn "$CONFIG_DIR has local changes; skipping git pull to preserve your edits."
    fi
    return
  fi

  if [ -e "$CONFIG_DIR" ]; then
    local backup="${CONFIG_DIR}.backup.$(date +%Y%m%d-%H%M%S)"
    warn "Backing up existing config to $backup"
    mv "$CONFIG_DIR" "$backup"
  fi

  log "Cloning Alacritty config into $CONFIG_DIR..."
  git clone "$REPO_URL" "$CONFIG_DIR"
  ok "Config installed at $CONFIG_DIR"
}

verify_install() {
  local platform="$1"

  if command -v alacritty >/dev/null 2>&1; then
    local ver
    ver="$(alacritty --version 2>/dev/null || true)"
    ok "Installed: $ver"
    # [general] import requires Alacritty >= 0.14
    if printf '%s\n' "$ver" | grep -qE '0\.(1[0-3]|[0-9])\.'; then
      warn "Alacritty < 0.14 detected. [general] import requires v0.14+ (consider snap/cargo/PPA)."
    fi
  else
    warn "alacritty binary not found in PATH yet."
  fi

  if [ "$platform" = "termux" ]; then
    cat <<'EOF'

Termux note:
  Alacritty requires Termux-X11 to display its GUI on Android:
    pkg install termux-x11-nightly
    termux-x11 :0 &
    DISPLAY=:0 alacritty &
EOF
  fi
}

main() {
  local platform
  platform="$(detect_platform)"

  if [ "$CONFIG_ONLY" = false ]; then
    install_packages "$platform"
    install_nerd_font "$platform"
  fi

  setup_config
  verify_install "$platform"
}

main "$@"
