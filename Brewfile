# Brewfile — 一次裝好所有依賴 / install every dependency in one shot:
#   cd ~/dotfiles && brew bundle
# 只檢查缺什麼不安裝 / Check what's missing without installing:  brew bundle check --verbose

# --- 核心 / Core ---
brew "stow"        # symlink manager for these dotfiles
brew "git"
# macOS 本來就有 zsh，這行是為了 Linuxbrew：那邊不裝就沒有。
# 在 macOS 上它只是多一份較新的 zsh，不會動到登入 shell（要換得自己 chsh）。
# macOS already ships zsh; this line is for Linuxbrew, where it is not there at
# all. On macOS it merely adds a newer zsh and never changes your login shell
# (that still needs chsh).
brew "zsh"
brew "neovim"

# 終端多工器由 install.sh 決定，透過 HOMEBREW_DOTFILES_MUX 傳進來：逗號分隔的
# herdr、tmux、herdr-app（herdr-app 不需要這裡的套件），舊的 "both" 等於 herdr,tmux。
# 一定要用 HOMEBREW_ 開頭：brew 會把其他自訂環境變數濾掉，Brewfile 讀不到。
# 直接跑 `brew bundle` 沒帶變數時預設兩個都裝，`brew bundle cleanup` 才不會
# 誤判成「該移除」。
# install.sh picks the multiplexers and passes them in as HOMEBREW_DOTFILES_MUX,
# a comma list of herdr, tmux and herdr-app (herdr-app needs nothing from here);
# the older "both" means herdr,tmux. The HOMEBREW_ prefix is required: brew
# scrubs other custom variables out of the environment before the Brewfile is
# evaluated. A bare `brew bundle` defaults to both, so `brew bundle cleanup`
# never reads an unset variable as "uninstall the other one".
mux = (ENV["HOMEBREW_DOTFILES_MUX"] || "both").split(",").map(&:strip)
mux |= %w[herdr tmux] if mux.include?("both")
brew "tmux"  if mux.include?("tmux")   # terminal multiplexer
brew "herdr" if mux.include?("herdr")  # terminal workspace manager, 逐步取代 tmux

# --- Shell 與導覽 / Shell & navigation ---
brew "fzf"         # fuzzy finder
brew "zoxide"      # smarter cd
brew "jq"          # merges claude/settings.json into ~/.claude/settings.json
brew "fd"          # fast find (fzf backend)
brew "ripgrep"     # fast grep (fzf / telescope backend)
brew "tree"
brew "coreutils"   # GNU coreutils -> `gls`, used by the ls alias

# --- 開發工具 / Dev tooling ---
brew "stylua"      # Lua formatter (see nvim/stylua.toml)
brew "chafa"       # renders the Neovim dashboard image
brew "uv"          # Python package/venv manager
brew "node"        # runtime for Claude Code plugin hooks (codex) and npm-based tooling

# --- 應用程式與字型 / Apps & fonts (macOS only; casks don't exist on Linux) ---
if OS.mac?
  cask "ghostty"
  # Nerd Font for p10k / tmux glyphs, plus the CJK fallback ghostty/config lists.
  # 若已手動裝過同名字型，這行會衝突失敗；install.sh 會忽略並繼續。
  # Conflicts (and fails) if the same font was installed manually;
  # install.sh treats that as non-fatal and carries on.
  cask "font-monaspice-nerd-font"
  cask "font-gensekigothic"
end
