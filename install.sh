#!/usr/bin/env bash
#
# 在 macOS 或 Linux（含 WSL）上安裝/更新這份 dotfiles
# Bootstrap / update these dotfiles on macOS / Linux (incl. WSL).
#
#   ./install.sh                     # 沿用目前已連結的選擇 / keep what is linked
#   ./install.sh --herdr             # 只要 herdr / herdr only
#   ./install.sh --herdr --tmux      # 可以任意組合 / any combination
#   ./install.sh --herdr-app --tmux  # herdr 桌面版加 tmux / desktop app plus tmux
#   ./install.sh --both              # 等於 --herdr --tmux / same as --herdr --tmux
#
# 可重複執行（idempotent）：每次都會重新連結所有設定；若有 Homebrew，會提議補裝
# Brewfile 缺少的套件。遇到既有的「真實檔案」會先自動備份成 .bak-<時間> 再連結。
# Re-running is safe (idempotent): it re-links every config and, if Homebrew is
# present, offers to install anything missing from the Brewfile. Any existing
# *real* file in the way is backed up to .bak-<timestamp> before linking, so
# nothing is clobbered.
set -euo pipefail

DOTFILES="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
cd "$DOTFILES"

# ---------- 輸出樣式 helpers / output style helpers ----------
# ▶ step   ℹ️ info (normal)   ✅ success   ⚠️ warning (non-fatal)   ❌ error (fatal)
if [ -t 1 ]; then
  C_INFO=$'\033[0;34m'; C_OK=$'\033[0;32m'; C_WARN=$'\033[0;33m'
  C_ERR=$'\033[0;31m';  C_STEP=$'\033[1;36m'; C_DIM=$'\033[2m'; C_RST=$'\033[0m'
else
  C_INFO=; C_OK=; C_WARN=; C_ERR=; C_STEP=; C_DIM=; C_RST=
fi
step() { printf '\n%s▶  %s%s\n' "$C_STEP" "$*" "$C_RST"; }
info() { printf '%sℹ️  %s%s\n'  "$C_INFO" "$*" "$C_RST"; }
ok()   { printf '%s✅ %s%s\n'   "$C_OK"   "$*" "$C_RST"; }
warn() { printf '%s⚠️  %s%s\n'  "$C_WARN" "$*" "$C_RST"; }
err()  { printf '%s❌ %s%s\n'   "$C_ERR"  "$*" "$C_RST" >&2; }
dim()  { printf '%s   %s%s\n'   "$C_DIM"  "$*" "$C_RST"; }

BACKUP_SUFFIX="bak-$(date +%Y%m%d-%H%M%S)"
BACKUP_COUNT=0

# $1 = 預定的備份路徑 / intended backup path. 時間只精確到秒，同一秒內備份兩次會撞名，
# 所以名字被占用時依序加上 -1、-2……直到找到空位。
# The timestamp has one-second resolution, so two backups in the same second
# would collide; when the name is taken, append -1, -2, ... until one is free.
free_backup_path() {
  local cand="$1" n=0
  while [ -e "$cand" ] || [ -L "$cand" ]; do
    n=$((n + 1))
    cand="$1-$n"
  done
  printf '%s\n' "$cand"
}

# 兩個多工器各自的「代表性連結」，偵測與清理都看這兩個路徑。herdr-app 的偵測另見
# detect_mux。
# The representative link for each multiplexer; detection and cleanup use these.
# herdr-app is detected separately, see detect_mux.
TMUX_LINK="$HOME/.config/tmux"
HERDR_LINK="$HOME/.config/herdr/config.toml"
DEFAULT_MUX="herdr"

# hypr/ 只給 Omarchy 用：Hyprland 快捷鍵覆寫在其他機器上沒有意義，所以只在
# 偵測到 Omarchy 時才連結。判斷方式與 .zshrc、hyprland.lua 一致：看 Omarchy 的
# 安裝目錄在不在（$OMARCHY_PATH，預設 /usr/share/omarchy）。
# hypr/ is Omarchy-only: the Hyprland keybinding overrides mean nothing on any
# other machine, so they are linked only when Omarchy is detected. Detection
# matches .zshrc and hyprland.lua: check for Omarchy's install directory
# ($OMARCHY_PATH, defaulting to /usr/share/omarchy).
OMARCHY_DIR="${OMARCHY_PATH:-/usr/share/omarchy}"
if [ -d "$OMARCHY_DIR" ]; then IS_OMARCHY=yes; else IS_OMARCHY=no; fi

# herdr-app（桌面版）要選了才連結，而且只有 Omarchy 與 macOS 有鍵位：Omarchy 用
# keys.linux.json，macOS 用 keys.macos.json。其他機器留空，選了也只會警告並跳過。
# herdr-app (the desktop app) is linked only when chosen, and only Omarchy and
# macOS have a keymap for it: keys.linux.json on Omarchy, keys.macos.json on
# macOS. Empty on any other machine, where choosing it only warns and skips it.
if [ "$IS_OMARCHY" = yes ]; then
  HERDR_APP_KEYMAP=linux
elif [ "$(uname -s)" = Darwin ]; then
  HERDR_APP_KEYMAP=macos
else
  HERDR_APP_KEYMAP=""
fi
HERDR_APP_KEYS_LINK="$HOME/.config/herdr-app/keys.json"

usage() {
  cat <<'EOF'
Usage: ./install.sh [--herdr] [--tmux] [--herdr-app] [--both]
                    [--install-deps | --no-install-deps] [--claude | --no-claude]

Options:
  --herdr             Set up herdr, the terminal multiplexer.
  --tmux              Set up tmux.
  --herdr-app         Set up the Herdr desktop app (Omarchy and macOS only), plus
                      Claude session restore when the Claude setup is on.
  --both              Same as --herdr --tmux (kept for older scripts).
  --install-deps      Install missing tools without asking (uses sudo).
  --no-install-deps   Never install anything, only report what is missing.
  --claude            Also apply the author's Claude Code setup: settings baseline,
                      global rules (agents/AGENTS.md, linked for Claude Code and,
                      when installed, Codex), skills and agents. Personal, so off
                      unless asked for or already linked.
  --no-claude         Skip it for this run; nothing already applied is undone.
  -h, --help          Show this help.

herdr, tmux and herdr-app are independent: combine the flags for any set, e.g.
--herdr-app --tmux. Passing any of them sets up exactly that set and unlinks the
rest. With none the script keeps whatever is already linked, so re-running it
as an updater never changes your setup. On a fresh machine it asks, or picks
herdr when it cannot (no terminal attached). DOTFILES_MUX takes the same names
as a comma list (e.g. DOTFILES_MUX=herdr-app,tmux; "both" still means
herdr,tmux) for scripted runs; a flag wins over the variable.

Switching only ever removes symlinks that point into this repo. Your tmux
plugins, herdr session files and any real config file are left untouched.

Missing tools are detected on every run. With a terminal attached the script
offers to install them with the system package manager (apt, pacman, dnf,
zypper, apk) or, on macOS, from the Brewfile; otherwise it prints the exact
command. DOTFILES_INSTALL_DEPS=<yes|no|ask> matches the flags above. Whatever is
still missing at the end is listed again, so the list never scrolls away.
EOF
}

# 判斷某個路徑是不是「指向這個 repo」的符號連結。
# True when the path is a symlink that resolves into this repo.
links_into_dotfiles() {
  local path="$1" target dir base
  [ -L "$path" ] || return 1
  target="$(readlink "$path")" || return 1
  case "$target" in
    /*) ;;
    *)  target="$(dirname "$path")/$target" ;;
  esac
  dir="$(dirname "$target")"
  base="$(basename "$target")"
  dir="$(cd "$dir" 2>/dev/null && pwd -P)" || return 1
  case "$dir/$base" in
    "$DOTFILES"/*) return 0 ;;
  esac
  return 1
}

# herdr、tmux、herdr-app 是三個獨立的開關，可任意組合。
# herdr, tmux and herdr-app are three independent toggles, in any combination.
USE_HERDR=no; USE_TMUX=no; USE_HERDR_APP=no

# $1 = herdr、tmux、herdr-app，或 both（等於 herdr 加 tmux，給舊的指令用）
# $1 = herdr, tmux, herdr-app, or both (herdr plus tmux, for older scripts)
select_mux() {
  case "$1" in
    herdr)     USE_HERDR=yes ;;
    tmux)      USE_TMUX=yes ;;
    herdr-app) USE_HERDR_APP=yes ;;
    both)      USE_HERDR=yes; USE_TMUX=yes ;;
    *) return 1 ;;
  esac
}

# $1 = 逗號或空白分隔的清單 / a comma or space separated list
select_mux_list() {
  local item
  for item in $(printf '%s' "$1" | tr ',' ' '); do
    select_mux "$item" || return 1
  done
}

# 目前選了哪些，固定順序、逗號分隔；Brewfile 與訊息都用這個格式。
# The current selection as a comma list in a fixed order, the format both the
# Brewfile and the messages use.
mux_list() {
  local l=""
  if [ "$USE_HERDR" = yes ];     then l="$l,herdr";     fi
  if [ "$USE_TMUX" = yes ];      then l="$l,tmux";      fi
  if [ "$USE_HERDR_APP" = yes ]; then l="$l,herdr-app"; fi
  printf '%s\n' "${l#,}"
}

# 從「目前連結了什麼」反推選擇，所以重跑 install.sh 更新時不會擅自換掉設定。
# herdr-app 看 keys.json 或 stow 連的 mod 檔：keys.json 可能是使用者自己的連結，
# 但 mod 仍然是這個 repo 連的。以前在 Omarchy 與 macOS 上自動連結的機器也因此會被
# 認出來，不用加參數就保留。有找到任何一項就回傳 0。
# Infer the choice from what is already linked, so running this as an updater
# never silently changes your setup. herdr-app counts when keys.json or the
# stowed mod file links here: keys.json may be the user's own link while the
# mod still comes from this repo. Machines where older versions linked it
# automatically (Omarchy, macOS) are recognised the same way and keep it with no
# flag. Returns 0 when anything was found.
detect_mux() {
  if links_into_dotfiles "$TMUX_LINK";  then USE_TMUX=yes;  fi
  if links_into_dotfiles "$HERDR_LINK"; then USE_HERDR=yes; fi
  if links_into_dotfiles "$HERDR_APP_KEYS_LINK" \
     || links_into_dotfiles "$HOME/.config/herdr-app/mods/prefix/main.js"; then
    USE_HERDR_APP=yes
  fi
  [ -n "$(mux_list)" ]
}

# 問題寫到 stderr，答案（逗號分隔的名稱）才不會混進 $(ask_mux) 的輸出。沒有鍵位的
# 平台不列 herdr-app。
# Prompt on stderr so only the answer (a comma list of names) lands in
# $(ask_mux). herdr-app is not offered where it has no keymap.
ask_mux() {
  local reply item out=""
  {
    printf '\n'
    printf 'Which do you use? (several allowed, e.g. 1,3)\n'
    printf '  1) herdr      terminal multiplexer (default)\n'
    printf '  2) tmux\n'
    if [ -n "$HERDR_APP_KEYMAP" ]; then
      printf '  3) herdr-app  desktop app (with Claude session restore)\n'
    fi
    printf 'Choice [1]: '
  } >&2
  if ! read -r reply; then reply=""; fi
  reply="${reply%$'\r'}"   # 從 pty 進來的輸入可能帶 CR / input via a pty may carry CR
  [ -n "$reply" ] || reply=1
  for item in $(printf '%s' "$reply" | tr ',' ' '); do
    case "$item" in
      1) item=herdr ;;
      2) item=tmux ;;
      3) [ -n "$HERDR_APP_KEYMAP" ] || return 1; item=herdr-app ;;
    esac
    out="$out,$item"
  done
  printf '%s\n' "${out#,}"
}

# ---------- 1. 選擇 herdr、tmux、herdr-app / Pick herdr, tmux, herdr-app ----------
MUX_ENV="${DOTFILES_MUX:-}"
MUX_FLAGS=""
# yes = 直接裝，no = 完全不裝，ask = 互動時才問（非互動等於 no）
# yes = install without asking, no = never install, ask = prompt when interactive
INSTALL_DEPS="${DOTFILES_INSTALL_DEPS:-ask}"
# Claude Code 的個人設定：空的 = 沿用現況（~/.claude/CLAUDE.md 已連到這個 repo 就繼續，
# 舊的 claude/CLAUDE.md 或新的 agents/AGENTS.md 都算）
# Personal Claude Code setup: empty = keep what is there (on once ~/.claude/CLAUDE.md
# links here, to the old claude/CLAUDE.md or the new agents/AGENTS.md alike)
CLAUDE_SETUP="${DOTFILES_CLAUDE:-}"
while [ $# -gt 0 ]; do
  case "$1" in
    --tmux|--herdr|--herdr-app|--both) MUX_FLAGS="$MUX_FLAGS,${1#--}"; shift ;;
    --install-deps)    INSTALL_DEPS="yes"; shift ;;
    --no-install-deps) INSTALL_DEPS="no";  shift ;;
    --claude)          CLAUDE_SETUP="yes"; shift ;;
    --no-claude)       CLAUDE_SETUP="no";  shift ;;
    -h|--help) usage; exit 0 ;;
    *) err "Unknown option: $1"; printf '\n' >&2; usage >&2; exit 2 ;;
  esac
done

case "$INSTALL_DEPS" in
  yes|no|ask) ;;
  1|true)  INSTALL_DEPS="yes" ;;
  0|false) INSTALL_DEPS="no"  ;;
  *) err "Unknown value in DOTFILES_INSTALL_DEPS: $INSTALL_DEPS (expected yes, no or ask)"; exit 2 ;;
esac

case "$CLAUDE_SETUP" in
  yes|no) ;;
  1|true)  CLAUDE_SETUP="yes" ;;
  0|false) CLAUDE_SETUP="no"  ;;
  "") if links_into_dotfiles "$HOME/.claude/CLAUDE.md"; then CLAUDE_SETUP="yes"; else CLAUDE_SETUP="no"; fi ;;
  *) err "Unknown value in DOTFILES_CLAUDE: $CLAUDE_SETUP (expected yes or no)"; exit 2 ;;
esac

step "Choosing herdr, tmux and herdr-app"
MUX_HINT="Change with flags, any combination: ./install.sh --herdr --tmux --herdr-app"
if [ -n "$MUX_FLAGS" ]; then
  select_mux_list "${MUX_FLAGS#,}"
  info "Using $(mux_list) (from the command line)"
elif [ -n "$MUX_ENV" ]; then
  if ! select_mux_list "$MUX_ENV" || [ -z "$(mux_list)" ]; then
    err "Unknown value in DOTFILES_MUX: $MUX_ENV (expected a comma list of herdr, tmux, herdr-app, or both)"
    exit 2
  fi
  info "Using $(mux_list) (from DOTFILES_MUX)"
elif detect_mux; then
  info "Keeping the current setup: $(mux_list)"
  dim "$MUX_HINT"
elif [ -t 0 ]; then
  if ! MUX_REPLY="$(ask_mux)" || ! select_mux_list "$MUX_REPLY"; then
    err "Please answer with the numbers listed, e.g. 1 or 1,3."
    exit 2
  fi
  info "Using $(mux_list)"
else
  select_mux "$DEFAULT_MUX"
  info "Nothing linked yet and no terminal to ask on, defaulting to $DEFAULT_MUX"
  dim "$MUX_HINT"
fi

# herdr-app 沒有這個平台的鍵位就跳過：不連結也不拆，其他選擇照常進行。只選了它的話
# 這一輪什麼都做不了，與其把其他連結拆掉，不如直接停下來。
# Without a keymap for this platform herdr-app is skipped: neither linked nor
# unlinked, and the rest of the selection goes ahead. When it was the only
# choice there is nothing to do, so stop rather than unlink everything else.
HERDR_APP_SKIPPED=no
if [ "$USE_HERDR_APP" = yes ] && [ -z "$HERDR_APP_KEYMAP" ]; then
  USE_HERDR_APP=no
  HERDR_APP_SKIPPED=yes
  if [ -z "$(mux_list)" ]; then
    err "herdr-app has a keymap only for Omarchy and macOS, and nothing else was chosen; nothing changed."
    dim "Pick something else too, e.g. ./install.sh --herdr"
    exit 2
  fi
  warn "Skipping herdr-app: its keymap exists only for Omarchy and macOS (continuing with $(mux_list))"
fi
MUX="$(mux_list)"

# Brewfile 讀這個變數決定要裝哪個多工器（逗號分隔的清單）。名字一定要有 HOMEBREW_
# 前綴，使用者端則是 DOTFILES_MUX，不要混淆。
# 否則 brew 會在評估 Brewfile 前把它從環境裡濾掉。
# The Brewfile reads this comma list to pick packages. The HOMEBREW_ prefix is
# mandatory: brew scrubs other custom variables from the environment before
# evaluating it.
export HOMEBREW_DOTFILES_MUX="$MUX"

# ---------- 2. 依賴套件 / Dependencies ----------
# 每行一個必備工具 / one required tool per line:
#   <偵測用指令 / command to probe>|<apt>|<pacman>|<dnf>|<zypper>|<apk>|<brew>
required_tools() {
  cat <<'EOF'
stow|stow|stow|stow|stow|stow|stow
git|git|git|git|git|git|git
zsh|zsh|zsh|zsh|zsh|zsh|zsh
nvim|neovim|neovim|neovim|neovim|neovim|neovim
fzf|fzf|fzf|fzf|fzf|fzf|fzf
rg|ripgrep|ripgrep|ripgrep|ripgrep|ripgrep|ripgrep
fd|fd-find|fd|fd-find|fd|fd|fd
tree|tree|tree|tree|tree|tree|tree
chafa|chafa|chafa|chafa|chafa|chafa|chafa
zoxide|zoxide|zoxide|zoxide|zoxide|zoxide|zoxide
jq|jq|jq|jq|jq|jq|jq
EOF
  if [ "$USE_TMUX" = yes ]; then
    printf 'tmux|tmux|tmux|tmux|tmux|tmux|tmux\n'
  fi
  # hypr/bindings.lua 的捲動模式（SUPER + '）靠 ydotool 送滾輪事件，只有 Omarchy 用得到。
  # Scroll mode in hypr/bindings.lua (SUPER + ') sends wheel events through
  # ydotool, so only Omarchy needs it.
  if [ "$IS_OMARCHY" = yes ]; then
    printf 'ydotool|ydotool|ydotool|ydotool|ydotool|ydotool|ydotool\n'
  fi
}

have_cmd() {
  case "$1" in
    # Debian/Ubuntu 的 fd-find 裝出來的執行檔叫 fdfind
    # Debian/Ubuntu's fd-find installs the binary as fdfind
    fd) command -v fd >/dev/null 2>&1 || command -v fdfind >/dev/null 2>&1 ;;
    *)  command -v "$1" >/dev/null 2>&1 ;;
  esac
}

# PKG_FIELD 是這個套件管理員在上面表格中的欄位編號。
# PKG_FIELD is this package manager's column number in the table above.
PKG_MGR=""; PKG_FIELD=""
if   command -v brew    >/dev/null 2>&1; then PKG_MGR="brew";   PKG_FIELD=7
elif command -v apt-get >/dev/null 2>&1; then PKG_MGR="apt";    PKG_FIELD=2
elif command -v pacman  >/dev/null 2>&1; then PKG_MGR="pacman"; PKG_FIELD=3
elif command -v dnf     >/dev/null 2>&1; then PKG_MGR="dnf";    PKG_FIELD=4
elif command -v zypper  >/dev/null 2>&1; then PKG_MGR="zypper"; PKG_FIELD=5
elif command -v apk     >/dev/null 2>&1; then PKG_MGR="apk";    PKG_FIELD=6
fi

# Homebrew 一律不用 sudo / Homebrew must never run under sudo
if [ "$(id -u)" -eq 0 ] || [ "$PKG_MGR" = brew ]; then SUDO=""; else SUDO="sudo"; fi

# 用 PKG_MGR 的語法組出「安裝這些套件」的完整指令，好讓使用者直接複製貼上。
# Build the full "install these packages" command for PKG_MGR, so it can be
# copy-pasted as-is.
install_cmd_for() {
  local pkgs="$1" s="${SUDO:+$SUDO }"
  case "$PKG_MGR" in
    brew)   printf 'brew install %s' "$pkgs" ;;
    apt)    printf '%sapt-get update && %sapt-get install -y %s' "$s" "$s" "$pkgs" ;;
    pacman) printf '%spacman -S --needed --noconfirm %s' "$s" "$pkgs" ;;
    dnf)    printf '%sdnf install -y %s' "$s" "$pkgs" ;;
    zypper) printf '%szypper install -y %s' "$s" "$pkgs" ;;
    apk)    printf '%sapk add %s' "$s" "$pkgs" ;;
  esac
}

# 掃一遍表格，把「指令不存在」的工具收進 MISSING_CMDS / MISSING_PKGS。
# Walk the table and collect every tool whose command is absent.
MISSING_CMDS=""; MISSING_PKGS=""
collect_missing() {
  local line cmd pkg
  MISSING_CMDS=""; MISSING_PKGS=""
  while IFS= read -r line; do
    [ -z "$line" ] && continue
    cmd="${line%%|*}"
    have_cmd "$cmd" && continue
    MISSING_CMDS="$MISSING_CMDS $cmd"
    if [ -n "$PKG_FIELD" ]; then
      pkg="$(printf '%s\n' "$line" | cut -d'|' -f"$PKG_FIELD")"
      MISSING_PKGS="$MISSING_PKGS $pkg"
    fi
  done <<EOF
$(required_tools)
EOF
  MISSING_CMDS="${MISSING_CMDS# }"
  MISSING_PKGS="${MISSING_PKGS# }"
}

# 沒裝成的東西留到最後再報一次，才不會被中間的訊息洗掉。
# Anything still missing is repeated at the very end, so it does not scroll away.
# bash 3.2（macOS 內建）在 set -u 下碰空陣列會炸，所以另外數一個計數器。
# bash 3.2 (the one macOS ships) trips over empty arrays under set -u, hence the
# separate counter.
TODO=(); TODO_COUNT=0
todo() { TODO+=("$1"); TODO_COUNT=$((TODO_COUNT + 1)); }
# 同理，只有使用者能決定的事收進 REMIND，最後的「Left for you」一起列出。
# Likewise, what only the user can decide goes into REMIND, listed at the end
# under "Left for you".
REMIND=(); REMIND_COUNT=0
remind() { REMIND+=("$1"); REMIND_COUNT=$((REMIND_COUNT + 1)); }

# $1 = 問句 / question. 只有互動時才問；非互動一律當作「否」。
# Only ask when interactive; a non-interactive run always answers "no".
confirm() {
  local reply
  [ -t 0 ] || return 1
  printf '%s [Y/n] ' "$1" >&2
  if ! read -r reply; then printf '\n' >&2; return 1; fi
  reply="${reply%$'\r'}"
  case "$reply" in
    ""|y|Y|yes|YES) return 0 ;;
    *) return 1 ;;
  esac
}

# $1 = 問句 / question. 所有安裝（Homebrew、發行版套件、herdr 安裝程式）都走這裡：
# yes 直接裝、no 一律不裝、ask 只在互動時問（沒有終端機就當作「否」，只印指令）。
# Every install (Homebrew, distro packages, the herdr installer) goes through
# this: yes installs, no never does, ask prompts only when interactive (no
# terminal means "no", so only the command is printed).
want_install() {
  case "$INSTALL_DEPS" in
    yes) return 0 ;;
    no)  return 1 ;;
    *)   confirm "$1" ;;
  esac
}

# Debian/Ubuntu 只給 fdfind，但 .zshrc 的 fzf 整合找的是 fd。
# Debian/Ubuntu ship only fdfind, while the fzf integration in .zshrc looks for fd.
link_fdfind() {
  command -v fdfind >/dev/null 2>&1 || return 0
  command -v fd     >/dev/null 2>&1 && return 0
  mkdir -p "$HOME/.local/bin"
  ln -sf "$(command -v fdfind)" "$HOME/.local/bin/fd"
  ok "Linked fdfind -> ~/.local/bin/fd (Debian calls the fd binary fdfind)"
}

step "Checking dependencies"
if [ "$PKG_MGR" = brew ]; then
  # 印給使用者的指令要自帶 HOMEBREW_DOTFILES_MUX，複製到別的 shell 才會裝對多工器。
  # The printed command carries HOMEBREW_DOTFILES_MUX, so pasting it into
  # another shell still installs the right multiplexer.
  BREW_LINE="HOMEBREW_DOTFILES_MUX=$MUX brew bundle --file=\"$DOTFILES/Brewfile\""
  # 全都裝好了就不用問，重跑時才不會每次都跳出問題。
  # Nothing to ask when everything is installed, so re-runs stay quiet.
  if brew bundle check --file="$DOTFILES/Brewfile" >/dev/null 2>&1; then
    ok "All Brewfile packages are ready"
  else
    warn "Homebrew found, some Brewfile packages are missing (selection: $MUX)"
    dim "$BREW_LINE"
    if want_install "Install them now with brew bundle?"; then
      if brew bundle --file="$DOTFILES/Brewfile"; then
        ok "All Brewfile packages are ready"
      else
        warn "Some Brewfile entries failed (e.g. a font already installed manually)"
        dim "This does not affect linking below, continuing."
      fi
    elif [ "$INSTALL_DEPS" = no ]; then
      info "Skipping the Brewfile (--no-install-deps)"
    else
      info "Skipping the Brewfile, run the command above to install it"
    fi
  fi
  collect_missing
  if [ -n "$MISSING_CMDS" ]; then
    warn "Missing tools: $MISSING_CMDS"
    dim "$(install_cmd_for "$MISSING_PKGS")"
    todo "Missing tools: $MISSING_CMDS  ->  $(install_cmd_for "$MISSING_PKGS")"
  else
    ok "All required tools are installed"
  fi
else
  collect_missing
  if [ -z "$MISSING_CMDS" ]; then
    ok "All required tools are installed"
  elif [ -z "$PKG_MGR" ]; then
    warn "Missing tools: $MISSING_CMDS"
    dim "No supported package manager found (apt, pacman, dnf, zypper, apk)."
    dim "Install those tools with your package manager, then re-run this script."
    todo "Missing tools: $MISSING_CMDS (install them with your package manager)"
  else
    warn "Missing tools: $MISSING_CMDS"
    INSTALL_LINE="$(install_cmd_for "$MISSING_PKGS")"
    dim "$INSTALL_LINE"
    RUN_IT=no
    if want_install "Install them now with $PKG_MGR?"; then
      RUN_IT=yes
    elif [ "$INSTALL_DEPS" = no ]; then
      info "Skipping the install (--no-install-deps)"
    fi
    if [ "$RUN_IT" = yes ]; then
      if sh -c "$INSTALL_LINE"; then
        collect_missing
        [ -z "$MISSING_CMDS" ] && ok "All required tools are installed"
      else
        warn "The install command failed (exit $?)"
      fi
    fi
    if [ -n "$MISSING_CMDS" ]; then
      todo "Missing tools: $MISSING_CMDS  ->  $(install_cmd_for "$MISSING_PKGS")"
    fi
  fi
  link_fdfind
fi

# 這幾個大多數發行版都沒包，只能各自安裝，所以單獨檢查並給出指令。
# These are not packaged by most distros, so check them separately and print the
# exact command for each one.
# 有 Homebrew 的話這幾個 Brewfile 都有，指令就給 brew 版本。
# With Homebrew the Brewfile covers these, so quote the brew command instead.
if [ "$PKG_MGR" = brew ]; then
  STYLUA_CMD="brew install stylua"
  UV_CMD="brew install uv"
else
  STYLUA_CMD="cargo install stylua"
  UV_CMD="curl -LsSf https://astral.sh/uv/install.sh | sh"
fi
if ! command -v stylua >/dev/null 2>&1; then
  warn "stylua is missing (Lua formatter for the Neovim config)"
  dim "  $STYLUA_CMD"
  todo "stylua  ->  $STYLUA_CMD"
fi
if ! command -v uv >/dev/null 2>&1; then
  warn "uv is missing (Python package/venv manager)"
  dim "  $UV_CMD"
  todo "uv  ->  $UV_CMD"
fi
if [ "$USE_HERDR" = yes ] && ! command -v herdr >/dev/null 2>&1; then
  warn "herdr is missing, and this run links its config"
  if [ "$PKG_MGR" = brew ]; then
    dim "  brew install herdr"
    todo "herdr  ->  brew install herdr"
  else
    dim "  curl -fsSL https://herdr.dev/install.sh | sh"
    HERDR_RUN=no
    if command -v curl >/dev/null 2>&1; then
      if want_install "Run the official herdr installer now?"; then HERDR_RUN=yes; fi
    else
      dim "  (curl is not installed, so this run cannot fetch it for you)"
    fi
    if [ "$HERDR_RUN" = yes ]; then
      if curl -fsSL https://herdr.dev/install.sh | sh; then
        ok "herdr installed"
      else
        warn "The herdr installer failed (exit $?)"
      fi
    fi
    command -v herdr >/dev/null 2>&1 \
      || todo "herdr  ->  curl -fsSL https://herdr.dev/install.sh | sh"
  fi
fi

# ydotool 要靠 daemon（使用者層的 ydotool.service）才能動。啟用不需要 sudo，所以直接做；
# 但只有目前就能寫 /dev/uinput（已在 input 群組且生效）時才順便啟動，否則 daemon 會因
# Restart=always 反覆失敗。input 群組本身留給使用者決定（見第 8 節的 [ydotool] 提醒）。
# 「已啟用」與「正在執行」分開看：第一次執行時可能啟用了卻沒能啟動（當時還不能寫
# /dev/uinput），之後重跑若裝置已可寫，就補啟動。都好了就什麼都不印。
# ydotool only works through its daemon (the user-level ydotool.service).
# Enabling it needs no sudo, so do it here; but start it right away only when
# /dev/uinput is already writable (in the input group, and in effect), or the
# daemon would fail over and over under Restart=always. Joining the input group
# is left to the user (see the [ydotool] reminder in section 8). "Enabled" and
# "active" are checked separately: an earlier run may have enabled the unit
# without starting it (the device was not writable yet), so a later run starts
# it once the device is writable. Silent once it is both.
if [ "$IS_OMARCHY" = yes ] && command -v ydotool >/dev/null 2>&1; then
  if [ "$(systemctl --user is-enabled ydotool.service 2>/dev/null || true)" != enabled ]; then
    if [ -w /dev/uinput ]; then YDOTOOL_NOW=(--now); else YDOTOOL_NOW=(); fi
    if systemctl --user enable ${YDOTOOL_NOW[@]+"${YDOTOOL_NOW[@]}"} --quiet ydotool.service; then
      if [ -w /dev/uinput ]; then
        ok "Enabled and started ydotool.service (scroll mode, SUPER + ')"
      else
        ok "Enabled ydotool.service (scroll mode, SUPER + ')"
        dim "It starts after a reboot, provided you are in the input group (see the end of this run)."
      fi
    else
      warn "Could not enable ydotool.service, scroll mode (SUPER + ') stays off"
      todo "ydotool daemon  ->  systemctl --user enable --now ydotool.service"
    fi
  elif ! systemctl --user is-active --quiet ydotool.service 2>/dev/null && [ -w /dev/uinput ]; then
    # 先前反覆失敗可能已碰到啟動次數上限，reset-failed 清掉才啟動得了。
    # Earlier failures may have hit the start limit; reset-failed clears it.
    systemctl --user reset-failed ydotool.service >/dev/null 2>&1 || true
    if systemctl --user start ydotool.service; then
      ok "Started ydotool.service (scroll mode, SUPER + ')"
    else
      warn "Could not start ydotool.service, scroll mode (SUPER + ') stays off"
      todo "ydotool daemon  ->  systemctl --user start ydotool.service"
    fi
  fi
fi

# ---------- 3. 連結步驟需要 GNU stow / stow is required for linking ----------
step "Checking for GNU stow"
if command -v stow >/dev/null 2>&1; then
  sv="$(stow --version 2>/dev/null | head -n1 || true)"
  ok "Found stow (${sv:-unknown})"
else
  err "GNU stow is required for the linking step but is not installed."
  if [ -n "$PKG_MGR" ]; then
    dim "$(install_cmd_for stow)"
  else
    dim "Install it with your package manager (macOS: brew install stow), then re-run this script."
  fi
  exit 1
fi

# ---------- 4. 建立設定檔連結 / Symlink the configs ----------
# 沒被選到的 herdr、tmux、herdr-app 直接讓 stow 跳過，其設定就不會出現在 ~/.config。
# Hide whatever of herdr, tmux and herdr-app was not picked, so its config never
# reaches ~/.config.
# 陣列可能是空的（全選又是 Omarchy），bash 3.2 在 set -u 下需要 ${a[@]+"${a[@]}"} 這種寫法。
# The array can be empty (all picked on Omarchy); bash 3.2 under set -u needs the
# ${a[@]+...} guard.
STOW_IGNORE=()
if [ "$USE_HERDR" = no ];     then STOW_IGNORE+=(--ignore='^herdr$');     fi
if [ "$USE_TMUX" = no ];      then STOW_IGNORE+=(--ignore='^tmux$');      fi
if [ "$USE_HERDR_APP" = no ]; then STOW_IGNORE+=(--ignore='^herdr-app$'); fi
# 不是 Omarchy 就連 hypr/、fcitx5/ 一起跳過（見上方 IS_OMARCHY）。
# Skip hypr/ and fcitx5/ unless this is Omarchy (see IS_OMARCHY above).
if [ "$IS_OMARCHY" = no ]; then
  STOW_IGNORE+=(--ignore='^hypr$' --ignore='^fcitx5$')
fi
# Herdr 桌面版會把執行期檔案寫進 ~/.config/herdr-app（每個 mod 資料夾裡也會）。
# 先建好真實目錄，stow 才會逐檔連結，而不是把整個目錄連進 repo。
# The Herdr desktop app writes runtime files into ~/.config/herdr-app (and
# into every mod folder). Create the real directories first so stow links
# file by file instead of folding a whole directory into this repo.
if [ "$USE_HERDR_APP" = yes ]; then
  mkdir -p "$HOME/.config/herdr-app/layouts" "$HOME/.config/herdr-app/mods/prefix" \
    "$HOME/.config/herdr-app/mods/space-toggle"
fi

# 先用「模擬模式」找出會被卡住的既有真實檔案，自動備份後再實際連結。
# 這一輪備份了哪些檔案記在 PKG_BACKUP_*，連結失敗時才搬得回去。
# Use stow's simulate mode first to find existing real files that would block
# linking, back them up, then link for real. This round's backups are recorded
# in PKG_BACKUP_*, so they can be moved back if linking fails.
PKG_BACKUP_PATH=(); PKG_BACKUP_BAK=(); PKG_BACKUP_N=0
backup_conflicts() {
  local pkg="$1" target="$2"
  local sim rel path bak
  PKG_BACKUP_PATH=(); PKG_BACKUP_BAK=(); PKG_BACKUP_N=0
  # --no = 模擬，不動任何檔案；|| true 避免 set -e 因模擬回傳非零而中斷
  # --no = simulate (touches nothing); `|| true` keeps set -e from aborting here
  sim="$(stow --dir "$DOTFILES" --target "$target" \
           ${STOW_IGNORE[@]+"${STOW_IGNORE[@]}"} --no --restow "$pkg" 2>&1 || true)"
  while IFS= read -r rel; do
    [ -z "$rel" ] && continue
    path="$target/$rel"
    # 只備份「存在、不是符號連結、也不是目錄」的真實檔案
    # Only back up a real file: it exists, is not a symlink, and is not a dir.
    if [ -e "$path" ] && [ ! -L "$path" ] && [ ! -d "$path" ]; then
      bak="$(free_backup_path "$path.$BACKUP_SUFFIX")"
      mv "$path" "$bak"
      warn "Backed up existing real file: $rel  ->  $(basename "$bak")"
      BACKUP_COUNT=$((BACKUP_COUNT + 1))
      PKG_BACKUP_PATH+=("$path"); PKG_BACKUP_BAK+=("$bak")
      PKG_BACKUP_N=$((PKG_BACKUP_N + 1))
    fi
  # 衝突訊息的措辭隨 stow 版本不同，兩種都要認得：
  #   2.3:  ... existing target is neither a link nor a directory: <path>
  #   2.4:  ... over existing target <path> since neither a link nor a directory ...
  # The conflict wording differs between stow versions; match both:
  #   2.3:  ... existing target is neither a link nor a directory: <path>
  #   2.4:  ... over existing target <path> since neither a link nor a directory ...
  done < <(printf '%s\n' "$sim" \
             | sed -n \
                 -e 's/.*existing target is neither a link nor a directory: //p' \
                 -e 's/.*over existing target \(.*\) since neither a link nor a directory.*/\1/p')
}

# 連結失敗時把這一輪的備份搬回原位，設定才不會憑空消失。原位置已經有東西（例如 stow
# 其實建了一部分連結）就不動，備份留在原處並說明。
# When linking fails, move this round's backups back so no config silently
# disappears. If something already sits at the original path (say stow did
# create part of the links), leave the backup where it is and say so.
restore_backups() {
  local i=0 path bak
  while [ "$i" -lt "$PKG_BACKUP_N" ]; do
    path="${PKG_BACKUP_PATH[$i]}"; bak="${PKG_BACKUP_BAK[$i]}"
    if [ -e "$path" ] || [ -L "$path" ]; then
      warn "Could not restore $path (something is there now), your file stays at $(basename "$bak")"
    else
      mv "$bak" "$path"
      warn "Restored $path from $(basename "$bak") since linking failed"
      BACKUP_COUNT=$((BACKUP_COUNT - 1))
    fi
    i=$((i + 1))
  done
}

link_pkg() {
  local pkg="$1" target="$2" label="$3"
  local out rc filtered
  backup_conflicts "$pkg" "$target"
  out="$(stow --dir "$DOTFILES" --target "$target" \
           ${STOW_IGNORE[@]+"${STOW_IGNORE[@]}"} --restow "$pkg" 2>&1)" && rc=0 || rc=$?
  # 濾掉舊版 stow 對 /mnt/c 外部符號連結（如 ~/.aws）產生的無害 BUG 噪音
  # Drop the harmless BUG noise old stow prints for external /mnt/c symlinks.
  filtered="$(printf '%s\n' "$out" | grep -v 'BUG in find_stowed_path' || true)"
  [ -n "$filtered" ] && printf '%s\n' "$filtered"
  if [ "$rc" -eq 0 ]; then
    ok "$label linked"
  else
    err "$label failed (stow exit $rc), see messages above"
    restore_backups
    return "$rc"
  fi
}

# 只移除「指向本 repo」的符號連結，真實檔案與執行期產物一律不動。
# Only removes symlinks pointing into this repo; real files and runtime
# artifacts are never touched.
# 第二個參數是完整的說明句，因為呼叫端的理由各不相同（換多工器 / 清舊殘骸）。
# The second argument is the whole sentence: callers unlink for different
# reasons (switching multiplexer versus clearing an old leftover).
unlink_if_ours() {
  local path="$1" reason="$2"
  if links_into_dotfiles "$path"; then
    rm -f "$path"
    warn "$reason: $path"
  fi
}

step "Linking configs with stow"
mkdir -p "$HOME/.config"
# herdr 會把 socket、log、session.json 寫進自己的設定目錄。先把它建成「真實目錄」，
# stow 才會只連結底下的 config.toml；否則在全新機器上整個目錄會被折疊成指向這個
# repo 的符號連結，執行期產物就會被寫進 dotfiles 裡。
# herdr writes sockets, logs and session.json into its own config dir. Create it
# as a real directory first so stow links just config.toml inside it; otherwise on
# a fresh machine stow folds the whole directory into one symlink into this repo
# and herdr's runtime files end up inside the dotfiles tree.
if [ "$USE_HERDR" = yes ]; then
  mkdir -p "$HOME/.config/herdr"
fi
# 同理，~/.config/hypr 裡還有 Omarchy 產生的 monitors.lua、input.lua 等機器專屬
# 檔案，只有 bindings.lua 該進 repo，所以也要先確保它是真實目錄。~/.config/fcitx5
# 也一樣，profile 與 conf/ 由 Omarchy 管，只有 config（快捷鍵）進 repo。
# Same story for ~/.config/hypr: it also holds Omarchy's machine-specific
# monitors.lua, input.lua and friends, and only bindings.lua belongs in the repo,
# so make sure it is a real directory too. Likewise ~/.config/fcitx5: Omarchy
# owns profile and conf/, only config (the hotkeys) lives here.
if [ "$IS_OMARCHY" = yes ]; then
  info "Omarchy detected ($OMARCHY_DIR), linking hypr/bindings.lua and fcitx5/config as well"
  mkdir -p "$HOME/.config/hypr" "$HOME/.config/fcitx5"
else
  dim "Not Omarchy, skipping hypr/ (Hyprland keybindings) and fcitx5/ (input method)"
fi
link_pkg "."   "$HOME/.config" "~/.config configs"
link_pkg "zsh" "$HOME"         "home-level zsh configs"

# herdr-app 只讀 ~/.config/herdr-app/keys.json，但同一個套件裡不能放兩個叫 keys.json 的檔，
# 所以 stow 不處理它（見 .stow-local-ignore），由這裡依平台連到對應的鍵位檔。
# The app reads only ~/.config/herdr-app/keys.json, and one package cannot hold
# two files with that name, so stow skips them (see .stow-local-ignore) and this
# links the platform's keymap instead.
if [ "$USE_HERDR_APP" = yes ]; then
  # 指向別處的連結是使用者自己的鍵位，不替換，只提醒；不存在、指向本 repo（例如換了平台）
  # 或是真實檔案（先備份）才連結。
  # A link pointing elsewhere is the user's own keymap: leave it and remind.
  # Link only when the path is absent, links into this repo (e.g. the other
  # platform's keymap) or is a real file (backed up first).
  HERDR_APP_KEYS_SRC="$DOTFILES/herdr-app/keys.$HERDR_APP_KEYMAP.json"
  if [ -L "$HERDR_APP_KEYS_LINK" ] \
     && [ "$(readlink "$HERDR_APP_KEYS_LINK")" = "$HERDR_APP_KEYS_SRC" ]; then
    ok "Herdr desktop app keymap already linked (keys.$HERDR_APP_KEYMAP.json)"
  elif [ -L "$HERDR_APP_KEYS_LINK" ] && ! links_into_dotfiles "$HERDR_APP_KEYS_LINK"; then
    warn "~/.config/herdr-app/keys.json links to $(readlink "$HERDR_APP_KEYS_LINK"), not this repo, left as is"
    remind "[herdr-app] keys.json is your own link; to use this repo's keymap: ln -sfn \"$HERDR_APP_KEYS_SRC\" ~/.config/herdr-app/keys.json"
  else
    if [ -e "$HERDR_APP_KEYS_LINK" ] && [ ! -L "$HERDR_APP_KEYS_LINK" ]; then
      HERDR_APP_KEYS_BAK="$(free_backup_path "$HERDR_APP_KEYS_LINK.$BACKUP_SUFFIX")"
      mv "$HERDR_APP_KEYS_LINK" "$HERDR_APP_KEYS_BAK"
      warn "Backed up existing real file: herdr-app/keys.json  ->  $(basename "$HERDR_APP_KEYS_BAK")"
      BACKUP_COUNT=$((BACKUP_COUNT + 1))
    fi
    ln -sfn "$HERDR_APP_KEYS_SRC" "$HERDR_APP_KEYS_LINK"
    ok "Herdr desktop app keymap linked (keys.$HERDR_APP_KEYMAP.json)"
  fi
fi

# 舊版目錄結構與忽略清單在 ~/.config 頂層留下的連結。stow 現在不會再建立它們，
# 但也不會回頭清，只能自己收：
#   .git / .gitignore  舊忽略清單漏掉，害 ~/.config 在 git 眼裡變成這個 repo
#   .neoconf.json      舊結構的殘留，真正的檔案在 ~/.config/nvim/ 底下
# 只認「指向本 repo 的符號連結」，同名的真實檔案或目錄一律不動。
# Links that older layouts and ignore lists left at the top of ~/.config. Stow
# no longer creates them but will not clean them up either, so do it here:
#   .git / .gitignore  missed by the old ignore list, made git treat ~/.config
#                      as this repo
#   .neoconf.json      stale path; the real file lives under ~/.config/nvim/
# Only symlinks into this repo are matched; a real file or directory of the
# same name is never touched.
for stale in .git .gitignore .neoconf.json; do
  unlink_if_ours "$HOME/.config/$stale" \
    "Removed a leftover $stale link that stow no longer creates"
done

# 換過選擇的話，把沒選到的項目留下的連結收掉。
# Clean up the links of whatever is no longer picked, if the choice changed.
if [ "$USE_TMUX" = no ]; then
  unlink_if_ours "$TMUX_LINK" "Unlinked the tmux config, tmux is not selected"
fi
if [ "$USE_HERDR" = no ]; then
  unlink_if_ours "$HERDR_LINK" "Unlinked the herdr config, herdr is not selected"
  # 只有在目錄已空（沒有 socket/log/session.json）時才會成功
  # Succeeds only when the dir is empty (no socket, log or session.json left)
  rmdir "$HOME/.config/herdr" 2>/dev/null || true
fi
# herdr-app 的連結就是 repo 裡 herdr-app/ 底下的每一項，加上 keys.json。目錄留著：
# app 自己的執行期檔案也在裡面。因為沒有鍵位而跳過時（HERDR_APP_SKIPPED）完全不動。
# herdr-app's links are every entry under herdr-app/ in the repo, plus
# keys.json. The directories stay: the app's own runtime files live there too.
# Left completely alone when skipped for lack of a keymap (HERDR_APP_SKIPPED).
if [ "$USE_HERDR_APP" = no ] && [ "$HERDR_APP_SKIPPED" = no ]; then
  unlink_if_ours "$HERDR_APP_KEYS_LINK" "Unlinked the herdr-app keymap, herdr-app is not selected"
  while IFS= read -r rel; do
    unlink_if_ours "$HOME/.config/herdr-app/$rel" "Unlinked a herdr-app config, herdr-app is not selected"
  done < <(cd "$DOTFILES/herdr-app" && find . -mindepth 1 ! -name 'keys.*.json' | sed 's|^\./||')
fi

# ---------- 5. ssh 連線復用的 socket 目錄 / ssh ControlMaster socket dir ----------
# ~/.ssh/config 不在這個 repo 裡。若它（或 ~/.ssh/config.d/ 底下可能被 Include 的檔案）
# 的 ControlPath 指向 ~/.ssh/sockets/，ssh 不會自己建這個目錄，少了它整條連線會直接
# 失敗（unix_listener: cannot bind to path），新機器很容易踩到。沒有這種設定就完全不動
# ~/.ssh。只用 grep 認 ~/、%d/ 與完整家目錄三種寫法，不解析 ssh 設定。
# ~/.ssh/config lives outside this repo. If it (or a file under ~/.ssh/config.d/
# it may Include) has a ControlPath in ~/.ssh/sockets/, ssh never creates that
# directory itself, and without it the whole connection fails (unix_listener:
# cannot bind to path), an easy trap on a fresh machine. Without such a setting
# ~/.ssh is left untouched. A plain grep matches the ~/, %d/ and full home path
# spellings; this is not an ssh config parser.
uses_ssh_sockets() {
  local f lines
  for f in "$HOME/.ssh/config" "$HOME"/.ssh/config.d/*; do
    [ -f "$f" ] || continue
    lines="$(grep -iE '^[[:space:]]*ControlPath[[:space:]=]' "$f" 2>/dev/null || true)"
    case "$lines" in
      *"~/.ssh/sockets/"*|*"%d/.ssh/sockets/"*|*"$HOME/.ssh/sockets/"*) return 0 ;;
    esac
  done
  return 1
}

if uses_ssh_sockets; then
  step "Preparing the ssh ControlMaster socket directory"
  if [ -d "$HOME/.ssh/sockets" ]; then
    ok "~/.ssh/sockets already exists"
  else
    mkdir -p "$HOME/.ssh/sockets"
    chmod 700 "$HOME/.ssh" "$HOME/.ssh/sockets"
    ok "Created ~/.ssh/sockets (mode 700) for the ControlPath in your ssh config"
  fi
fi

# ---------- 6. Claude Code 設定 / Claude Code settings ----------
# claude/settings.json 只放該在每台機器都一樣的鍵（attribution、外掛……），不是完整設定檔。
# Claude Code 的 user 層沒有 local 覆寫檔，所以不能用符號連結：連過去之後本機才有的
# model、statusLine 等鍵就會被 repo 那份蓋掉。改成把 repo 的鍵合併進本機檔案：repo 有的
# 鍵以 repo 為準，本機多出來的鍵原樣保留，兩邊都有的物件遞迴合併。
# claude/settings.json holds only the keys that should match on every machine
# (attribution, plugins...), not a full settings file. Claude Code has no
# user-level local override file, so a symlink would let the repo copy wipe
# machine-only keys such as model or statusLine. Instead the repo keys are
# merged into the local file: repo keys win, keys that exist only locally are
# kept as they are, and objects present on both sides merge recursively.
#
# 這個合併（jq 的 *）會把陣列整個換掉，所以 baseline 裡不能有陣列。hook 都是陣列，
# 因此每組 hook 各放一個片段 claude/<名稱>/hooks.json，合併完再逐項處理，模式由
# hook_mode 依選擇決定：add 只補上還沒有的項目（比對 command），remove 只刪掉每個
# hook 都屬於這個片段的項目，keep 不動。使用者自己的項目（包括混了我們 command 的
# 項目）一律保留。
# That merge (jq's *) replaces arrays whole, so the baseline must hold no
# arrays. Hooks are arrays, so each set of hooks is a fragment of its own,
# claude/<name>/hooks.json, applied entry by entry after the merge in the mode
# hook_mode derives from the selection: add appends only the entries that are
# not there yet (matched by command), remove drops only entries whose every
# hook belongs to that fragment, keep does nothing. The user's own entries
# (including any that mix one of our commands with theirs) are always kept.
CLAUDE_HOOK_FRAGMENTS="herdr herdr-app commit-prose"

# $1 = 片段名稱 / fragment name. herdr-app 的模式見 7b 的 RESTORE_HOOKS。
# herdr-app's mode is RESTORE_HOOKS, see 7b.
hook_mode() {
  case "$1" in
    herdr)     if [ "$USE_HERDR" = yes ]; then echo add; else echo remove; fi ;;
    herdr-app) echo "$RESTORE_HOOKS" ;;
    commit-prose) echo add ;;
  esac
}

# 所有片段加上各自的模式，組成 $frags 給下面的 filter 用。
# Every fragment with its mode, as the $frags array the filter below takes.
claude_hook_frags() {
  local name
  for name in $CLAUDE_HOOK_FRAGMENTS; do
    jq -c --arg mode "$(hook_mode "$name")" '{mode: $mode, hooks}' "$DOTFILES/claude/$name/hooks.json"
  done | jq -sc .
}

CLAUDE_HOOKS_FILTER='
  def apply($f):
    [$f.hooks[][].hooks[].command] as $ours
    | if $f.mode == "add" then
        reduce ($f.hooks | to_entries[]) as $ev (.;
          reduce $ev.value[] as $entry (.;
            [.hooks[$ev.key][]?.hooks[]?.command] as $have
            | if all($entry.hooks[].command; IN($have[])) then .
              else .hooks[$ev.key] = ((.hooks[$ev.key] // []) + [$entry]) end))
      elif $f.mode == "remove" then
        reduce ($f.hooks | keys[]) as $k (.;
          if .hooks[$k]? == null then .
          else .hooks[$k] |= map(select(
                   (.hooks | type) == "array" and (.hooks | length) > 0
                   and all(.hooks[]; .command | IN($ours[])) | not))
               | if (.hooks[$k] | length) == 0 then del(.hooks[$k]) else . end
          end)
      else . end;
  reduce $frags[] as $f (.; apply($f))'

# 權限規則也是陣列，放在 claude/permissions.json，合併後逐條補上還沒有的，本機自己的
# 規則與順序原樣保留，不刪任何一條。
# Permission rules are arrays too. They live in claude/permissions.json and are
# added rule by rule after the merge when missing; the machine's own rules and
# their order are kept, and none is ever removed.
CLAUDE_PERMS="$DOTFILES/claude/permissions.json"
CLAUDE_PERMS_FILTER='
  reduce ($perms[0].permissions | to_entries[]) as $e (.;
    (.permissions[$e.key] // []) as $have
    | .permissions[$e.key] = $have + ($e.value - $have))'

merge_claude_settings() {
local name wants_hooks=no
step "Merging Claude Code settings"
CLAUDE_SETTINGS="$HOME/.claude/settings.json"
CLAUDE_BASELINE="$DOTFILES/claude/settings.json"
for name in $CLAUDE_HOOK_FRAGMENTS; do
  if [ "$(hook_mode "$name")" = add ]; then wants_hooks=yes; fi
done
if ! command -v jq >/dev/null 2>&1; then
  if [ ! -e "$CLAUDE_SETTINGS" ]; then
    mkdir -p "$HOME/.claude"
    cp "$CLAUDE_BASELINE" "$CLAUDE_SETTINGS"
    chmod 600 "$CLAUDE_SETTINGS"
    ok "Created ~/.claude/settings.json from claude/settings.json"
    if [ "$wants_hooks" = yes ]; then
      warn "jq is missing, so the hooks (herdr, session restore) were not added"
      todo "jq  ->  $(install_cmd_for jq)"
    fi
  else
    warn "jq is missing, so claude/settings.json was not merged into ~/.claude/settings.json"
    todo "jq  ->  $(install_cmd_for jq)"
  fi
elif [ ! -e "$CLAUDE_SETTINGS" ]; then
  mkdir -p "$HOME/.claude"
  jq --argjson frags "$(claude_hook_frags)" "$CLAUDE_HOOKS_FILTER" "$CLAUDE_BASELINE" \
    | jq --slurpfile perms "$CLAUDE_PERMS" "$CLAUDE_PERMS_FILTER" >"$CLAUDE_SETTINGS"
  chmod 600 "$CLAUDE_SETTINGS"
  ok "Created ~/.claude/settings.json from claude/settings.json and the hooks"
elif ! current="$(jq -c . "$CLAUDE_SETTINGS" 2>&1)"; then
  warn "~/.claude/settings.json is not valid JSON, left untouched"
  dim "$current"
else
  merged="$(jq -s '.[0] * .[1]' "$CLAUDE_SETTINGS" "$CLAUDE_BASELINE" \
            | jq --argjson frags "$(claude_hook_frags)" "$CLAUDE_HOOKS_FILTER" \
            | jq --slurpfile perms "$CLAUDE_PERMS" "$CLAUDE_PERMS_FILTER")"
  if [ "$(printf '%s' "$merged" | jq -c .)" = "$current" ]; then
    ok "~/.claude/settings.json already has every key from claude/settings.json"
  else
    # 直接寫回原檔（不走 mv），檔案若是符號連結也會寫到它指向的地方。
    # Write in place (no mv) so a symlinked settings.json is followed, not replaced.
    printf '%s\n' "$merged" >"$CLAUDE_SETTINGS"
    ok "Merged claude/settings.json into ~/.claude/settings.json"
  fi
fi
}

# ---------- 7. Claude Code 指示、skills 與 agents / Claude Code instructions, skills, agents ----------
# 全域規則 agents/AGENTS.md 沒有機器專屬的內容，直接連成 ~/.claude/CLAUDE.md
# （repo 裡的 claude/CLAUDE.md 只是指向它的相容連結）。自寫的 skills 與 agent 角色在另一個 repo
# （xavierforge/skills），這裡負責 clone、更新與連結，所以新機器跑完 install.sh 就齊了。
# The global rules, agents/AGENTS.md, hold nothing machine-specific, so they are a
# plain symlink at ~/.claude/CLAUDE.md (claude/CLAUDE.md in the repo is only a
# compatibility link to them for machines not yet re-linked). The personal
# skills and agent roles live in their own repo (xavierforge/skills); clone, update
# and link it here so one install.sh run sets up a new machine completely.
SKILLS_REPO="https://github.com/xavierforge/skills.git"
SKILLS_DIR="${DOTFILES_SKILLS_DIR:-$HOME/playground/skills}"

# 把 $HOME 縮寫成 ~；${x/#$HOME/~} 在新版 bash 會再展開 ~，不能用。
# Shorten $HOME to ~; newer bash expands the ~ in ${x/#$HOME/~} again.
short() {
  case "$1" in
    "$HOME"/*) printf '~%s' "${1#"$HOME"}" ;;
    *)         printf '%s' "$1" ;;
  esac
}

# $1 = 來源 / source, $2 = 連結 / link. 真實檔案或目錄先備份；指向別處的連結直接換掉，
# 並印出原本的目標。
# Back up a real file or directory first; a link pointing elsewhere is replaced
# after printing its old target.
link_file() {
  local src="$1" dest="$2" old bak
  if [ -L "$dest" ]; then
    old="$(readlink "$dest")"
    [ "$old" = "$src" ] && return 0
    rm -f "$dest"
    warn "Replaced link $(short "$dest") (was $old)"
  elif [ -e "$dest" ]; then
    bak="$dest.$BACKUP_SUFFIX"
    # skill 目錄留在 ~/.claude/skills 裡會被當成另一個 skill 載入，所以移到外面。
    # A skill directory left inside ~/.claude/skills would still load as a skill,
    # so move it out.
    if [ -d "$dest" ]; then
      mkdir -p "$HOME/.claude/replaced"
      bak="$HOME/.claude/replaced/$(basename "$dest").$BACKUP_SUFFIX"
    fi
    bak="$(free_backup_path "$bak")"
    mv "$dest" "$bak"
    warn "Backed up existing $(short "$dest")  ->  $(short "$bak")"
    BACKUP_COUNT=$((BACKUP_COUNT + 1))
  fi
  ln -s "$src" "$dest"
}

# 目錄裡指向 skills repo、但來源已不存在的連結（skill 改名或刪除）順手清掉。
# Drop links into the skills repo whose source is gone (renamed or removed).
prune_dead_links() {
  local l
  for l in "$1"/*; do
    if [ -L "$l" ] && [ ! -e "$l" ]; then
      case "$(readlink "$l")" in
        "$SKILLS_DIR"/*) rm -f "$l"; warn "Removed dead link $(short "$l")" ;;
      esac
    fi
  done
}

# 有 ~/.codex 或 codex 指令就當作這台機器用 Codex。
# Treat the machine as a Codex one when ~/.codex exists or codex is on PATH.
CODEX_RULES="$HOME/.codex/AGENTS.md"
has_codex() {
  [ -d "$HOME/.codex" ] || command -v codex >/dev/null 2>&1
}

link_claude_files() {
step "Linking Claude Code instructions, skills and agents"
mkdir -p "$HOME/.claude/skills" "$HOME/.claude/agents"
link_file "$DOTFILES/agents/AGENTS.md" "$HOME/.claude/CLAUDE.md"
ok "~/.claude/CLAUDE.md linked"
# Codex 讀同一份全域規則。只換掉 ~/.codex/AGENTS.md 本身：Omarchy 讓它指向共用的
# ~/.agents/AGENTS.md，那份與其他工具的連結都不動；換掉時 link_file 會印出原本的目標。
# Codex reads the same global rules. Only ~/.codex/AGENTS.md itself is replaced:
# Omarchy points it at the shared ~/.agents/AGENTS.md, which stays untouched along
# with the other harnesses' links; link_file prints the old target when replacing.
if has_codex; then
  link_file "$DOTFILES/agents/AGENTS.md" "$CODEX_RULES"
  ok "~/.codex/AGENTS.md linked"
fi

if [ ! -e "$SKILLS_DIR" ]; then
  mkdir -p "$(dirname "$SKILLS_DIR")"
  if git clone --quiet "$SKILLS_REPO" "$SKILLS_DIR"; then
    ok "Cloned the skills repo to $(short "$SKILLS_DIR")"
  else
    warn "Could not clone $SKILLS_REPO"
    todo "skills repo  ->  git clone $SKILLS_REPO $SKILLS_DIR"
  fi
elif [ -d "$SKILLS_DIR/.git" ]; then
  # 只在「main、工作目錄乾淨」時快轉，其他情況一律不動。
  # Fast-forward only on a clean main; anything else is left alone.
  if [ "$(git -C "$SKILLS_DIR" branch --show-current)" = main ] \
     && [ -z "$(git -C "$SKILLS_DIR" status --porcelain)" ]; then
    if git -C "$SKILLS_DIR" pull --ff-only --quiet; then
      ok "Skills repo is up to date ($(git -C "$SKILLS_DIR" rev-parse --short HEAD))"
    else
      warn "Could not fast-forward $(short "$SKILLS_DIR"), linking what is there"
    fi
  else
    warn "$(short "$SKILLS_DIR") is dirty or not on main, not updating it"
  fi
else
  warn "$(short "$SKILLS_DIR") exists but is not a git repo, skipping skills and agents"
fi

if [ -d "$SKILLS_DIR/skills" ]; then
  # skill 內部用 ~/.claude/skills/<name> 互相引用，所以一定要連到這裡。
  # Skills refer to each other through ~/.claude/skills/<name>, so link them there.
  for d in "$SKILLS_DIR"/skills/*/; do
    [ -f "$d/SKILL.md" ] || continue
    d="${d%/}"
    link_file "$d" "$HOME/.claude/skills/$(basename "$d")"
  done
  for f in "$SKILLS_DIR"/agents/claude/*.md; do
    [ -f "$f" ] || continue
    link_file "$f" "$HOME/.claude/agents/$(basename "$f")"
  done
  prune_dead_links "$HOME/.claude/skills"
  prune_dead_links "$HOME/.claude/agents"
  ok "Skills and agents linked from $(short "$SKILLS_DIR")"
fi
}

# ---------- 7b. herdr-app 的 Claude session restore / Claude session restore for herdr-app ----------
# herdr-app 的每個終端機都跑在 herdr-core（hc）裡；重開機後只回來一個空 shell。
# hc-claude-session.sh（Claude Code hook）把 session id 標在終端機上，登入時
# hc-claude-restore 在回到 shell 的終端機裡打 `claude --resume <id>`。三個檔案放在
# claude/herdr-app/，在 Linux 由 systemd user unit、在 macOS 由 LaunchAgent 於登入時執行。
# Every herdr-app terminal runs in herdr-core (hc); after a reboot each comes
# back as a plain shell. hc-claude-session.sh (a Claude Code hook) labels the
# terminal with its session id, and at login hc-claude-restore types
# `claude --resume <id>` into the terminals that are back at a shell. The files
# live in claude/herdr-app/, run at login by a systemd user unit on Linux and a
# LaunchAgent on macOS.
#
# 只在選了 herdr-app 且 Claude 設定開著時安裝；取消 herdr-app（Claude 設定開著）時
# 移除，只動指向本 repo 的連結、內容與 repo 相同的 LaunchAgent，以及上面的兩個 hook
# 項目。--no-claude 照既有規則什麼都不拆；因為沒有鍵位而跳過 herdr-app 時也不動。
# Installed only when herdr-app is picked with the Claude setup on. Removed when
# herdr-app is deselected (Claude setup on), touching only links into this
# repo, a LaunchAgent identical to the repo copy, and the two hook entries
# above. --no-claude undoes nothing, as everywhere else; neither does skipping
# herdr-app for lack of a keymap.
RESTORE_SRC="$DOTFILES/claude/herdr-app"
RESTORE_HOOK="$HOME/.claude/hooks/hc-claude-session.sh"
RESTORE_BIN="$HOME/.local/bin/hc-claude-restore"
RESTORE_UNIT="hc-claude-restore.service"
RESTORE_UNIT_LINK="$HOME/.config/systemd/user/$RESTORE_UNIT"
RESTORE_PLIST_NAME="local.hc-claude-restore.plist"
RESTORE_PLIST="$HOME/Library/LaunchAgents/$RESTORE_PLIST_NAME"
if [ "$USE_HERDR_APP" = yes ]; then
  RESTORE_HOOKS=add
elif [ "$HERDR_APP_SKIPPED" = yes ]; then
  RESTORE_HOOKS=keep
else
  RESTORE_HOOKS=remove
fi

# 跟 repo 內容一模一樣的真實檔案（例如先手動複製過去的）直接換成連結，不必備份。
# A real file identical to the repo copy (say, copied by hand earlier) is
# replaced by the link without a backup.
link_restore_file() {
  if [ -f "$2" ] && [ ! -L "$2" ] && cmp -s "$1" "$2"; then rm -f "$2"; fi
  link_file "$1" "$2"
}

install_session_restore() {
  local state bak
  step "Setting up Claude session restore for herdr-app"
  mkdir -p "$HOME/.claude/hooks" "$HOME/.local/bin"
  link_restore_file "$RESTORE_SRC/hc-claude-session.sh" "$RESTORE_HOOK"
  link_restore_file "$RESTORE_SRC/hc-claude-restore" "$RESTORE_BIN"
  if [ "$HERDR_APP_KEYMAP" = macos ]; then
    # launchd 登入時不一定載入符號連結的 plist，所以複製一份。這裡不 load：
    # RunAtLoad 會立刻執行，往終端機裡打字。下次登入才生效。
    # launchd may skip a symlinked plist at login, so copy it. Not loaded here:
    # RunAtLoad would run it right away and type into terminals. It applies
    # from the next login.
    mkdir -p "$HOME/Library/LaunchAgents"
    if ! cmp -s "$RESTORE_SRC/$RESTORE_PLIST_NAME" "$RESTORE_PLIST"; then
      if [ -e "$RESTORE_PLIST" ] || [ -L "$RESTORE_PLIST" ]; then
        bak="$(free_backup_path "$RESTORE_PLIST.$BACKUP_SUFFIX")"
        mv "$RESTORE_PLIST" "$bak"
        warn "Backed up existing $(short "$RESTORE_PLIST")  ->  $(basename "$bak")"
        BACKUP_COUNT=$((BACKUP_COUNT + 1))
      fi
      cp "$RESTORE_SRC/$RESTORE_PLIST_NAME" "$RESTORE_PLIST"
      ok "Installed the LaunchAgent $(short "$RESTORE_PLIST") (runs from the next login)"
    fi
  else
    mkdir -p "$HOME/.config/systemd/user"
    link_restore_file "$RESTORE_SRC/$RESTORE_UNIT" "$RESTORE_UNIT_LINK"
    # 只 enable 不 start：start 會立刻往終端機裡打 claude --resume。
    # Enable without starting: starting would type claude --resume into terminals.
    if ! command -v systemctl >/dev/null 2>&1; then
      warn "systemd is not available, so $RESTORE_UNIT cannot run at login"
      dim "Run hc-claude-restore by hand after logging in."
    else
      state="$(systemctl --user is-enabled "$RESTORE_UNIT" 2>/dev/null || true)"
      if [ "$state" != enabled ]; then
        if systemctl --user enable --quiet "$RESTORE_UNIT"; then
          ok "Enabled $RESTORE_UNIT (runs from the next login)"
        else
          warn "Could not enable $RESTORE_UNIT, sessions will not be resumed after a reboot"
          todo "session restore  ->  systemctl --user enable $RESTORE_UNIT"
        fi
      fi
    fi
  fi
  ok "Claude session restore linked (resumes Claude in herdr-app terminals after a reboot)"
}

remove_session_restore() {
  if links_into_dotfiles "$RESTORE_UNIT_LINK" && command -v systemctl >/dev/null 2>&1 \
     && [ "$(systemctl --user is-enabled "$RESTORE_UNIT" 2>/dev/null || true)" = enabled ]; then
    # disable 也會刪掉這個連結 / disable removes the link as well
    if systemctl --user disable --quiet "$RESTORE_UNIT"; then
      warn "Disabled $RESTORE_UNIT, herdr-app is not selected"
    fi
  fi
  unlink_if_ours "$RESTORE_UNIT_LINK" "Unlinked the session restore unit, herdr-app is not selected"
  unlink_if_ours "$RESTORE_HOOK" "Unlinked the session restore hook, herdr-app is not selected"
  unlink_if_ours "$RESTORE_BIN" "Unlinked hc-claude-restore, herdr-app is not selected"
  if [ -f "$RESTORE_PLIST" ] && cmp -s "$RESTORE_SRC/$RESTORE_PLIST_NAME" "$RESTORE_PLIST"; then
    rm -f "$RESTORE_PLIST"
    warn "Removed the session restore LaunchAgent, herdr-app is not selected: $RESTORE_PLIST"
  fi
}

if [ "$CLAUDE_SETUP" = yes ]; then
  merge_claude_settings
  link_claude_files
  # commit 訊息檢查的 hook 腳本 / the commit message check the commit-prose hook runs
  mkdir -p "$HOME/.claude/hooks"
  link_file "$DOTFILES/claude/commit-prose/check-commit-message.sh" "$HOME/.claude/hooks/check-commit-message.sh"
  case "$RESTORE_HOOKS" in
    add)    install_session_restore ;;
    remove) remove_session_restore ;;
  esac
else
  step "Claude Code setup"
  info "Skipped: personal to the author, add --claude to apply it"
fi

# ---------- 8. 只能由使用者決定的項目 / What only the user can decide ----------
# 這裡只檢查、只提醒，不會幫忙設定：身分、登入、個人喜好因人而異，不該寫死在 repo。
# 給 agent 的處理方式寫在 AGENTS.md。
# Check and remind only, never set anything: identity, logins and taste differ per
# person and do not belong in the repo. AGENTS.md tells agents how to follow up.
# 檔案的實體位置在 repo 裡就算，不要求檔案本身是連結：~/.config/nvim 可能整個目錄被
# stow 折疊成一個連結，底下的檔案就是一般檔案。
# True when the file physically lives in this repo. The file itself need not be a
# link: stow may fold all of ~/.config/nvim into one link, leaving plain files below.
lives_in_dotfiles() {
  local dir root
  if links_into_dotfiles "$1"; then return 0; fi
  dir="$(cd "$(dirname "$1")" 2>/dev/null && pwd -P)" || return 1
  root="$(cd "$DOTFILES" && pwd -P)"
  [ ! -L "$1" ] || return 1
  case "$dir/" in
    "$root"/*) return 0 ;;
  esac
  return 1
}

# 有桌面環境才需要字型；ssh 進去的伺服器用的是本機終端機的字型。
# Fonts matter only with a desktop; a server over ssh uses the local terminal's.
has_desktop() {
  [ -d /usr/share/wayland-sessions ] || [ -d /usr/share/xsessions ]
}

check_user_setup() {
  local login_shell="" f n
  [ -n "$(git config --global user.name 2>/dev/null || true)" ] \
    || remind "[git-name] git config --global user.name \"<your name>\""
  [ -n "$(git config --global user.email 2>/dev/null || true)" ] \
    || remind "[git-email] git config --global user.email \"<your email>\""

  if ! command -v gh >/dev/null 2>&1; then
    remind "[gh] install the GitHub CLI, then: gh auth login && gh auth setup-git"
  elif ! gh auth status >/dev/null 2>&1; then
    remind "[gh] gh auth login && gh auth setup-git"
  fi

  if command -v getent >/dev/null 2>&1; then
    login_shell="$(getent passwd "$(id -un)" | cut -d: -f7 || true)"
  elif command -v dscl >/dev/null 2>&1; then
    login_shell="$(dscl . -read "/Users/$(id -un)" UserShell 2>/dev/null | awk '{print $2}' || true)"
  fi
  case "${login_shell:-${SHELL:-}}" in
    */zsh) ;;
    *) remind "[shell] chsh -s \"\$(command -v zsh)\", then log out or reboot" ;;
  esac
  [ -f "$HOME/.p10k.zsh" ] || remind "[p10k] run: p10k configure (or copy ~/.p10k.zsh from another machine)"

  if [ "$(uname)" != Darwin ] && has_desktop && command -v fc-list >/dev/null 2>&1; then
    for f in "MonaspiceNe Nerd Font" "GenSekiGothic2 TW"; do
      [ -n "$(fc-list "$f" 2>/dev/null)" ] || remind "[font] install \"$f\" (README, Other tools)"
    done
  fi
  [ -f "$DOTFILES/ghostty/local" ] || ! command -v ghostty >/dev/null 2>&1 \
    || remind "[ghostty] optional: per-machine font-size in ~/.config/ghostty/local (README, Ghostty)"

  if [ "$CLAUDE_SETUP" = yes ] && [ "$USE_HERDR" = yes ] && [ ! -e "$HOME/.claude/hooks/herdr-agent-state.sh" ]; then
    remind "[herdr] herdr integration install claude (the SessionStart hook needs it)"
  fi
  # Omarchy 更新可能把 ~/.codex/AGENTS.md 改回它自己的連結；只提醒，不中斷。
  # An Omarchy update may restore its own ~/.codex/AGENTS.md link; warn, never fail.
  if links_into_dotfiles "$HOME/.claude/CLAUDE.md" && has_codex \
     && { [ -e "$CODEX_RULES" ] || [ -L "$CODEX_RULES" ]; } \
     && [ "$(readlink "$CODEX_RULES" 2>/dev/null || true)" != "$DOTFILES/agents/AGENTS.md" ]; then
    warn "~/.codex/AGENTS.md does not link to agents/AGENTS.md; re-run ./install.sh --claude"
  fi
  if [ "$USE_HERDR_APP" = yes ] && [ "$CLAUDE_SETUP" = no ] && ! links_into_dotfiles "$RESTORE_HOOK"; then
    remind "[herdr-app] Claude session restore (resume Claude after a reboot) needs the Claude setup: ./install.sh --claude"
  fi

  if [ "$IS_OMARCHY" = yes ] && [ -f "$HOME/.config/fcitx5/profile" ] \
     && ! grep '^Name=' "$HOME/.config/fcitx5/profile" | grep -qvE '^Name=(Default|keyboard-.*)$'; then
    remind "[input] no input method besides the keyboard; if you need one: omarchy setup input"
  fi

  # 加進 input 群組後，你執行的程式都能讀取原始輸入裝置（包括鍵盤），所以留給使用者決定。
  # 查群組資料庫（id -nG <name>），不是目前行程那份可能過時的群組（plain id -nG）。
  # Joining input lets every program you run read raw input devices (keyboard
  # included), hence left to the user. Ask the group database (id -nG <name>),
  # not this process's possibly stale groups (plain id -nG).
  if [ "$IS_OMARCHY" = yes ] && command -v ydotool >/dev/null 2>&1 \
     && ! id -nG "$(id -un)" | tr ' ' '\n' | grep -qx input; then
    remind "[ydotool] sudo usermod -aG input \"\$USER\", then reboot (scroll mode needs it; lets your programs read raw input devices)"
  fi

  # 不是這個 repo 的 nvim 外掛檔會讓 lazy-lock.json 在各台之間來回變動。
  # nvim plugin files that are not ours make lazy-lock.json flap between machines.
  n=0
  for f in "$HOME"/.config/nvim/lua/plugins/*.lua; do
    if [ -e "$f" ] && ! lives_in_dotfiles "$f"; then n=$((n + 1)); fi
  done
  [ "$n" -eq 0 ] || remind "[nvim] $n plugin file(s) in ~/.config/nvim/lua/plugins are not from this repo"
}

step "Checking what only you can set"
check_user_setup
[ "$REMIND_COUNT" -gt 0 ] || ok "Nothing left to set by hand"

# ---------- 9. 收尾 / Wrap up ----------
step "Done"
if [ "$BACKUP_COUNT" -gt 0 ]; then
  warn "Backed up $BACKUP_COUNT existing file(s) with suffix .$BACKUP_SUFFIX"
  dim "Delete them once the new setup looks good; to restore, rename a .$BACKUP_SUFFIX file back."
fi
if [ "$TODO_COUNT" -gt 0 ]; then
  warn "Still to install (nothing below was installed by this run):"
  for item in ${TODO[@]+"${TODO[@]}"}; do
    dim "$item"
  done
  dim "The configs are linked either way; those tools just stay unavailable."
fi
if [ "$REMIND_COUNT" -gt 0 ]; then
  warn "Left for you (never set by this script):"
  for item in ${REMIND[@]+"${REMIND[@]}"}; do
    dim "$item"
  done
fi
ok "Selected: $MUX"
if [ "$USE_TMUX" = yes ]; then
  dim "tmux plugins live outside this repo: clone TPM once, then press <prefix> + I (see README)."
fi
if [ "$IS_OMARCHY" = yes ]; then
  ok "Omarchy: Hyprland keybindings and fcitx5 hotkeys linked"
  dim "Apply and validate with: hyprctl reload && hyprctl configerrors"
  dim "Reload fcitx5 with: fcitx5-remote -r"
fi
if [ "$USE_HERDR_APP" = yes ]; then
  ok "Herdr desktop app config linked with the $HERDR_APP_KEYMAP keymap"
fi
ok "All done! Open a new shell (or run 'source ~/.zshrc') to pick up changes."
