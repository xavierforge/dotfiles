[English](./README.md) | [繁體中文](./README.zh-TW.md)

# 安裝

Clone 到家目錄，然後執行 bootstrap 腳本：

```bash
git clone https://github.com/xavierforge/dotfiles.git ~/dotfiles
cd ~/dotfiles
./install.sh
```

> 確認登入 shell 是 **zsh**（`echo $SHELL`）。若不是，用
> `chsh -s "$(command -v zsh)"` 切換後重開終端機，否則 `.zshrc` 根本不會載入。
> macOS 預設就是 zsh，但很多 Linux 發行版不是。

`install.sh` 會用 GNU Stow 連結所有設定檔，並檢查這些設定需要的工具是不是都裝
好了。缺什麼會直接列出名字，附上這台機器對應的安裝指令（Homebrew、apt、pacman、
dnf、zypper 或 apk），而且可以直接讓腳本幫你執行：

```
▶  Checking dependencies
⚠️  Missing tools: stow zsh fd chafa
   sudo apt-get update && sudo apt-get install -y stow zsh fd-find chafa
Install them now with apt? [Y/n]
```

回答 `n` 就什麼都不裝，設定檔照樣會連結好。跑完之後，還沒裝的東西會在最後再列
一次，不會被中間的訊息捲掉。它不會幫你安裝套件管理器。

```bash
./install.sh --install-deps      # 不問，直接裝缺少的工具
./install.sh --no-install-deps   # 只回報，絕不安裝
```

腳本化的情境可以用 `DOTFILES_INSTALL_DEPS=<yes|no|ask>`。沒有終端機的執行
（被 pipe、CI）一律不會自己安裝，只會把指令印出來。

`~/.ssh/config` 不在這個 repo 裡。如果它（或 `~/.ssh/config.d/` 底下的檔案）的
`ControlPath` 指向 `~/.ssh/sockets/`（寫成 `~/.ssh/sockets/...` 或
`%d/.ssh/sockets/...`），`install.sh` 會在這個目錄不存在時幫你建好（權限 `700`）：
ssh 不會自己建立它，全新機器上少了它，每條連線都會直接失敗
（`unix_listener: cannot bind to path`）。沒有這種設定的話，`~/.ssh` 完全不會被動到。

> 如果 Stow 抱怨目標已存在（例如你本來就有 `~/.zshrc`），請先備份或刪掉那個
> 檔案。Stow 不會覆寫不是它建立的檔案。

### 選擇多工器與桌面版

這個 repo 同時放了兩套終端多工器與 [Herdr 桌面版](#herdr-桌面版)的設定，install.sh
只會連結你選的。三者是各自獨立的開關，參數可以任意組合：

```bash
./install.sh --herdr              # 只要 herdr（全新機器的預設）
./install.sh --tmux               # 只要 tmux
./install.sh --herdr --tmux       # 兩個多工器都要（--both 效果相同，留給舊的腳本）
./install.sh --herdr-app          # 只要桌面版
./install.sh --herdr-app --tmux   # 其他任何組合
```

不帶參數直接跑 `./install.sh` 會沿用目前已經連結的組合，所以拿它當更新腳本不會偷偷
改掉你的設定；舊版自動幫你連好桌面版的機器也一樣會保留。全新機器上它會問一題（可以
複選，例如 `1,3`）；沒有終端可問時（例如腳本內呼叫）就預設 herdr。腳本化的場景可以
用 `DOTFILES_MUX` 以逗號分隔指定同樣的名稱，例如 `DOTFILES_MUX=herdr-app,tmux`
（`both` 仍代表 herdr 加 tmux），參數優先於變數。

只要帶了這幾個參數，就是「剛好這幾個」：沒列到的會被取消連結，所以在已有 herdr 與
tmux 的機器上跑 `--herdr` 會拿掉 tmux。不帶參數才是「維持現狀」。

桌面版只有 Omarchy 與 macOS 的鍵位。在其他機器上選它只會警告並跳過（不連結也不拆）；
如果只選了它，這次執行會直接停下，什麼都不改。

切換是非破壞性的：只會移除「指向這個 repo」的符號連結，tmux 外掛、herdr 的
session 檔案、桌面版自己寫的檔案，以及任何真實設定檔都不會被動到。沒被選到的多工器
在 Brewfile 裡會直接跳過，不會被安裝。

### macOS
先裝一次 [Homebrew](https://brew.sh/)，剩下的交給 `./install.sh`
（在 macOS 上 Brewfile 也會一併裝好 Ghostty 與 Nerd Font）。

### Linux
不需要 Homebrew：`./install.sh` 會直接用發行版自己的套件管理器（apt、pacman、
dnf、zypper 或 apk），而且安裝前一定會先問。想自己手動裝的話：

```bash
# Debian/Ubuntu
sudo apt install stow git zsh neovim tmux fzf ripgrep fd-find tree chafa zoxide
# Arch
sudo pacman -S stow git zsh neovim tmux fzf ripgrep fd tree chafa zoxide
```

（用 herdr 的話可以拿掉 `tmux`；腳本只會檢查你選的那一套多工器。）

注意事項：
- 多數發行版的套件庫沒有 `stylua` 與 `uv`，所以腳本只會印出指令：
  `cargo install stylua` 與 [uv 安裝器](https://docs.astral.sh/uv/)。
- `herdr` 同樣沒有發行版套件。有 Homebrew 的話由 Brewfile 提供；沒有的話腳本會
  問你要不要跑 `curl -fsSL https://herdr.dev/install.sh | sh`
  （見下方 [Herdr](#herdr)）。
- Debian/Ubuntu 的 `fd` 執行檔叫 `fdfind`。腳本兩個名字都認得，而且在只有
  `fdfind` 時會自動連結成 `~/.local/bin/fd`，讓 fzf 整合找得到（`.zshrc` 已經
  把那個目錄加進 `PATH`）。

連結完成後，`install.sh` 會在「Left for you」列出只能由你決定的項目（git 身分、`gh`
登入、登入 shell、p10k、字型……），不會代為設定。交給 agent 安裝的話，
[AGENTS.md](./AGENTS.md) 會告訴它該問你什麼。

# 更新

```bash
cd ~/dotfiles
git pull
./install.sh          # 重新連結新檔案 + 提議安裝 Brewfile 新增的相依套件
                      #   （會沿用目前的 herdr/tmux/herdr-app 選擇）
```

其他常用指令：

```bash
brew update && brew upgrade   # 升級所有 Homebrew 套件（macOS）
brew bundle cleanup           # 列出已經不在 Brewfile 裡的套件
                              #   加 --force 才會真的移除
stow --target ~/.config -D .  # 解除所有連結（install 的反向操作）
```

# Tmux 外掛（TPM）

只有選了 `tmux` 才需要看這段。Tmux 外掛由
[TPM](https://github.com/tmux-plugins/tpm) 管理，**不會**納入本 repo 版控。
設定檔連結完成後，做一次設定即可：

```bash
# 1. 把 TPM clone 到 tmux.conf 預期的位置
git clone https://github.com/tmux-plugins/tpm ~/.tmux/plugins/tpm
```

2. 啟動 tmux，按 `<prefix> + I`（prefix 是 `Ctrl + S`）安裝 `tmux.conf` 裡列出的
   所有外掛。之後用 `<prefix> + U` 更新。

# Herdr

[Herdr](https://herdr.dev) 是正在取代 tmux 的終端工作區管理器，設定檔為
`herdr/config.toml`，`install.sh --herdr` 會把它連到 herdr 讀取的位置
`~/.config/herdr/config.toml`。

Herdr 由 Homebrew 管理（在 Brewfile 裡），升級走 `brew upgrade herdr`，
**不要**用內建的 `herdr update`，那個自我更新器是給官方安裝腳本裝在
`~/.local/bin/herdr` 的版本用的，會去覆寫 brew 管理的檔案。同理，
`herdr channel set preview` 的 preview 頻道在 brew 上也拿不到，brew 只跟 stable。
真的要用 preview，就得改回官方安裝腳本：

```bash
curl -fsSL https://herdr.dev/install.sh | sh
```

改完設定後讓執行中的 server 重新載入（不必重開 session）：

```bash
herdr server reload-config
```

主題沿用 herdr 自己的預設（Catppuccin，深色），而且 `auto_switch` 必須維持關閉
（預設就是 `false`）。Ghostty 固定用 Catppuccin Frappe，`auto_switch` 一旦打開，
herdr 主題就會跟著 macOS 外觀切成 latte（白色），和深色的終端機湊在一起。

> `~/.config/herdr/` 同時放 socket、log 與 `session.json`，所以 install.sh 會先
> `mkdir -p` 這個真實目錄，讓 Stow 只連結 `config.toml`。少了這一步，Stow 會在
> 全新機器上把整個目錄折疊成一個指向本 repo 的符號連結，執行期檔案就會被寫進
> dotfiles 裡。

# Claude Code

`claude/settings.json` 放的是 [Claude Code](https://code.claude.com/docs/en/settings)
使用者層級設定裡「每台機器都該一樣」的那幾個鍵。它是基底，不是完整檔案：
`install.sh` 用 `jq` 把它合併進 `~/.claude/settings.json`（沒有檔案時直接建一份）。
repo 有的鍵以 repo 為準，本機才有的鍵（`model`、`modelSettings`、狀態列、其他外掛）
原樣保留，而且不做符號連結，所以 Claude Code 自己寫入的改動不會變成 repo 的 diff。
要推送新設定，改 repo 的檔案再跑一次 `./install.sh` 即可。

放進 repo 的主因是 `attribution` 這一段：`commit`、`pr` 設成 `""`、`sessionUrl` 設成
`false`，換新機器 Claude Code 也不會再往 commit 加 `Co-Authored-By: Claude`，或在 PR
加「Generated with Claude Code」。（`includeCoAuthoredBy` 是這個開關的舊名字，已棄用。）

其他內容：

- `cleanupPeriodDays: 3650`：session 逐字稿（也就是 `/resume` 能回溯的範圍）保留
  十年，而不是預設的 30 天。
- `enabledPlugins` + `extraKnownMarketplaces`：skill-creator、rust-analyzer-lsp、
  codex 三個外掛，加上 codex 所屬的 `openai-codex` marketplace。
- `skipDangerousModePermissionPrompt`、`theme`、`agentPushNotifEnabled`：跳過
  bypass permissions 的確認框、深色主題、推播通知到手機。

刻意不放、視為機器專屬的：`model`、`modelSettings`（各模型的 effort）、`remoteControlAtStartup`、coralline 的
`statusLine`，以及 `retrovis-mod` 需要的 `CLAUDE_CODE_ENABLE_FUNCTION_HOOKS` 環境變數。

這一整節都是個人設定，所以要自己開：`./install.sh --claude`（或
`DOTFILES_CLAUDE=yes`）。`~/.claude/CLAUDE.md` 已經連到這個 repo 的機器，之後直接重跑就會
沿用；`--no-claude` 則是這次跳過。

`agents/AGENTS.md`（全域規則，旁邊是 `agents/upstream.md`）會連結到 `~/.claude/CLAUDE.md`；`claude/CLAUDE.md` 只是指向它的連結，讓還連著舊路徑的機器在下次跑 `./install.sh` 前照常運作。有裝 Codex（有 `~/.codex` 或 `codex` 指令）的話，同一份也會連到 `~/.codex/AGENTS.md`；在 Omarchy 上只會換掉它指向共用 `~/.agents/AGENTS.md` 的連結（會印出原本的目標，那份 stub 和其他工具的連結都不動），之後 Omarchy 更新若把連結改回去，下次跑會提醒。skills 與 agent 角色來自
[xavierforge/skills](https://github.com/xavierforge/skills)：`install.sh` 會 clone 到
`~/playground/skills`（可用 `DOTFILES_SKILLS_DIR` 改），在乾淨的 `main` 上才快轉更新，
再把每個 skill 連到 `~/.claude/skills`、每個角色連到 `~/.claude/agents`。擋路的真實檔案
會先備份。所以同步一台機器就是在這裡 `git pull`，再跑 `./install.sh`。

hook 不放在 `claude/settings.json` 裡。合併用的是 `jq` 的遞迴物件合併，陣列會整個
取代，放在那裡的 hook 清單會把本機自己的 hook 洗掉。所以每組 hook 各自是一個片段，
合併完之後逐項處理（比對 command）：選了對應的項目、而且還沒有才加上；沒選就移除；
你自己的項目一律不動。

- `claude/herdr/hooks.json`，選了 herdr 時：herdr 整合的 `SessionStart` hook，把 agent
  狀態回報給 herdr 的 pane。它執行的 `~/.claude/hooks/herdr-agent-state.sh` 由
  `herdr integration install claude` 寫入，**不在**這個 repo 裡；裝好之前 hook 啟動時
  會失敗，但無害（執行結束時會提醒）。
- `claude/herdr-app/hooks.json`，選了桌面版時：[session restore](#claude-session-restore)
  的 hook。
- `claude/commit-prose/hooks.json`，一律加入：Bash 的 `PostToolUse` hook。`git commit`
  之後讀剛寫下的訊息，內文如果在固定寬度被折行（hard-wrap），就要 agent amend。近期
  commit 多數本來就折行的 repo 視為採用那種寫法，不檢查；可用
  `git config hooks.commitProse skip` 或 `check` 手動指定。腳本
  `check-commit-message.sh` 連到 `~/.claude/hooks/`，需要 `jq`。訊息裡有破折號也會提醒。

權限規則同樣是陣列，所以放在 `claude/permissions.json`，缺的才逐條補上，不會刪除：
`gh pr merge`、`gh pr ready`、強制 `git push` 之前先詢問，以及不讀 `.env`。換一種
寫法的 push（`git -C . push`）或在 shell 裡 `cat .env` 不會被比對到；這些規則是底線，
不是牆。

> 舊版把 herdr 的 hook 放在 baseline 裡，所以每台機器都合併進去了。沒選 herdr 的機器
> 下次跑 `--claude` 時會把它移除。這些檔案裡的路徑都用 `$HOME`，macOS 和 Linux 共用。

# 其他工具

Herdr 與 tmux 只在選了才安裝（見[選擇多工器與桌面版](#選擇多工器與桌面版)），其餘工具一律安裝。

- [Herdr](https://herdr.dev)（終端工作區管理器，逐步取代 tmux）
- [Ghostty](https://ghostty.org/)
  - [MonaspiceNe Nerd Font](https://www.nerdfonts.com/font-downloads)（Monaspace Neon，p10k 圖示必要）
  - [GenSekiGothic2 TW](https://github.com/ButTaiwan/genseki-font)（源石黑體，CJK 後備字型，漢字才會用台灣字形；Linux 上把 release 的 ttc 檔解壓到 `~/.local/share/fonts`）
- [Zsh](https://www.zsh.org/)
  - [zinit](https://github.com/zdharma-continuum/zinit)
  - [Powerlevel10k](https://github.com/romkatv/powerlevel10k)
  - [zoxide](https://github.com/ajeetdsouza/zoxide)
  - [fzf](https://github.com/junegunn/fzf)
  - [uv](https://github.com/astral-sh/uv)（選用）
  - [tree](https://formulae.brew.sh/formula/tree)（選用）
- [Tmux](https://github.com/tmux/tmux)
  - [tpm](https://github.com/tmux-plugins/tpm)（外掛管理器）
- [NeoVim](https://neovim.io/)
  - [chafa](https://hpjansson.org/chafa/)（dashboard 圖片渲染必要）
  - [markdown-preview.nvim](https://github.com/iamcco/markdown-preview.nvim)（在瀏覽器預覽 Markdown，由 LazyVim 的 markdown extra 帶入；ssh 時改走隧道模式，見[遠端 Markdown 預覽（ssh）](#遠端-markdown-預覽ssh)）
- [Omarchy](https://omarchy.org/)（只有 `hypr/bindings.lua` 與 `fcitx5/config`，且只在
  偵測到 Omarchy 時連結；見 [Hyprland / Omarchy](#hyprland--omarchy)）
  - [ydotool](https://github.com/ReimuNotMoe/ydotool)（捲動模式 `Super + '` 必要）

# 遠端 Markdown 預覽（ssh）

在 ssh 進去的遠端主機上開 Neovim 時，`markdown-preview.nvim` 會自動切成隧道模式
（偵測 `SSH_CONNECTION`，本機的 Neovim 不受影響）：預覽伺服器固定綁在遠端的
`127.0.0.1:8765`，不對外開放，並把預覽網址寫到遠端的 `~/.cache/mkdp-url`。

1. 在本機開隧道連上遠端（port 要和遠端一致）：

   ```sh
   ssh -L 8765:127.0.0.1:8765 <ssh-host>
   ```

2. 在遠端的 Neovim 裡對 Markdown 檔執行 `:MarkdownPreview`。
3. 在本機另一個終端執行 `mdp <ssh-host>`（`.zshrc` 提供的函式），它會經 ssh
   讀取網址並用預設瀏覽器開啟。常用的主機可以 `export MDP_HOST=<ssh-host>`，之後
   直接打 `mdp` 即可。

想換 port 的話，在遠端設定 `MKDP_PORT` 環境變數，並把步驟 1 的 `-L` 改成同一個數字。

# ssh 遠端的剪貼簿（OSC 52）

在 ssh 進去的遠端主機上用 Neovim 複製（`y`、`yy` 之類），內容會直接進到你面前這台
機器的系統剪貼簿。LazyVim 偵測到 `SSH_CONNECTION` 時會把 `clipboard` 清空，所以
`nvim/lua/config/options.lua` 把它改回 `unnamedplus`，並明確指定 Neovim 內建的
OSC 52 provider：複製的內容會以終端機跳脫序列送出，而不是卡死在遠端。tmux 之所以
轉得過去，是因為 `tmux.conf` 設了 `set -s set-clipboard on`（預設的 `external` 只
轉發 tmux 自己的複製動作，不會轉發 pane 裡的程式送出的 OSC 52），本機的 Ghostty 再
把它寫進系統剪貼簿。遠端 tmux copy mode 的複製（`v` 之後按 `y`）走的是同一條路，
一樣會回到本機剪貼簿。OSC 52 與終端機無關，不支援的終端機只會忽略這段序列，Neovim
內部的複製貼上照常運作。

貼上不走同一條路。遠端 Neovim 的 `p` 讀的是 Neovim 自己的 register，因為 OSC 52 的
「讀取」是刻意不用的：各家終端機對「讓程式讀我的剪貼簿」處理方式不一致（有的每次
詢問、有的直接拒絕、有的根本沒實作）。要把本機剪貼簿的內容貼到遠端，用終端機自己的
貼上快捷鍵即可（macOS 是 `Cmd + V`，Omarchy 是 `Super + V` 或 `Shift + Insert`）。

# 快捷鍵

只列自己客製化的部分。LazyVim / Ghostty / Tmux / Herdr 原生預設快捷鍵不重複列出。

## Hyprland / Omarchy

只在 Omarchy 機器上連結（`install.sh` 檢查 `/usr/share/omarchy` 或 `$OMARCHY_PATH`
是否存在，其他機器一律略過 `hypr/` 與 `fcitx5/`）。Omarchy 預設的 `Super + 方向鍵` 保留不動，
這裡是在其上加一組 Vim 的 `h/j/k/l`。刻意不用 `Super + H/J/K/L`：Windows 會攔截
部分 Super 組合（`Win + L` 會鎖定 Windows），所以多加一層 `Shift`。

| Key | Action |
| --- | --- |
| `Super + Shift + H / J / K / L` | 焦點移到 左 / 下 / 上 / 右 的視窗 |
| `Super + Ctrl + Shift + H / J / K / L` | 把視窗往 左 / 下 / 上 / 右 交換 |
| `Ctrl + Space` | 切換中文（注音）／英文輸入法（`Super + I` 一樣可用） |
| `Super + Ctrl + Return` | 開啟或 focus [Herdr 桌面版](#herdr-桌面版)（Omarchy 預設是在終端機裡開 herdr；沒裝桌面版時保留預設） |
| `Super + Shift + A` | 開啟或 focus ChatGPT 桌面版（Omarchy 預設是用瀏覽器開 chatgpt.com 網頁版；沒裝桌面版時保留預設） |
| `Super + '` | 捲動模式：`j / k` 捲一格、`d / u` 捲半頁、`h / l` 左右捲；`Esc`、`q` 或再按 `Super + '` 離開 |

改完後用 `hyprctl reload && hyprctl configerrors` 套用並檢查。

`Ctrl + Space` 要兩邊一起改：`fcitx5/config` 把它加進切換鍵，`hypr/bindings.lua`
拿掉 Omarchy 在終端機裡「按 `Ctrl + Space` 只切回英文」的綁定（那是留給 tmux prefix
用的，herdr 的 prefix 是 `Ctrl + S`，不會撞到）。Omarchy 重新設定輸入法時會把
`Control+space` 從 fcitx5 拿掉並換成真實檔案；遇到的話重跑 `./install.sh` 再
`fcitx5-remote -r` 即可。

捲動模式透過 [ydotool](https://github.com/ReimuNotMoe/ydotool) 對游標底下的視窗送出
滾輪事件。在 Omarchy 上，`install.sh` 會把 `ydotool` 當成必備工具，並啟用它的使用者層
服務（`ydotool.service`）。daemon 還需要你的帳號在 `input` 群組裡，但腳本不會代為設定，
因為加入後你執行的程式都能讀取原始輸入裝置；`[ydotool]` 提醒會給出指令
（`sudo usermod -aG input "$USER"`），重新開機後生效。

### Herdr 桌面版

`herdr-app/` 放的是 [Herdr](https://herdr.dev) 桌面版設定裡手寫的部分，選了它
（`--herdr-app`，只限 Omarchy 與 macOS）才會連結到 `~/.config/herdr-app/`：

- `keys.linux.json` 與 `keys.macos.json`：兩份鍵位。`install.sh` 會把對應平台的
  那份連成 `keys.json`（stow 透過 `.stow-local-ignore` 跳過這兩個檔）。
  Linux 版是 Herdr 的預設鍵位，加上 `Ctrl + h/j/k/l` 在 pane 之間移動，以及
  `Ctrl + S` 當 tmux 式的 prefix。macOS 版是 Herdr 的 macOS 預設鍵位（以 Cmd 為主），
  加上 `Ctrl + h/j/k/l`、用 `Option + 1..9` 選分頁，以及同樣的 `Ctrl + S` prefix。
- `mods/prefix/`：prefix 的提示列。按 `Ctrl + S` 再按一個鍵（`|` 和 `_` 切分、
  `c` 新分頁、`1` 到 `9` 選 space、`r` 調整大小模式等）。`Ctrl + S` 再按 `M` 是切到
  某台機器：回到上次離開時的 space，沒有的話就到它的第一個 space；那台機器一個 space
  都沒有時才開新的。要改鍵位就編輯 `main.js` 最上面的 `BINDINGS` 表，提示列也是從
  這張表產生的。
- `mods/space-toggle/`：按 ``Alt + ` ``（macOS 是 ``Option + ` ``）回到上一個顯示的
  space，像 `Alt + Tab` 一樣，再按一次就切回來。這個 mod 住在一個隱藏的常駐視窗裡，所以每個
  版面都要從指令面板（"Space toggle: on / off"）開一次。
- `layouts/glass.json`：選用的版面，是預設版面的複本，背景 80% 不透明。App 照樣用
  自己的版面啟動；要用這個版面，在 Linux 按 `Ctrl + Shift + L`、在 macOS 按
  `Cmd + Shift + L` 切換過去。顏色是寫死的深色色碼，所以
  版面固定用深色的 `graphite` 主題，系統切到淺色模式時也維持深色；要用淺色或其他主題，
  就把檔案裡的 `theme` 和 `colors` 一起改掉。

在 Omarchy 上，`hypr/bindings.lua` 還會把這個 App 的視窗標成終端機，這樣
`Super + C` / `Super + V` 在裡面的複製貼上才會跟 Ghostty 一樣。

`~/.config/herdr-app/` 裡其餘的檔案都是 App 自己寫的，不進這個 repo。手動改過
`keys.linux.json` 或 `keys.macos.json` 之後，Herdr 之後新增的預設快捷鍵也要自己補進去。

#### Claude session restore

桌面版的每個終端機都跑在 herdr-core（`hc`）裡。重開機後，保留下來的終端機只會在原本的
資料夾回來一個空的 shell，裡面原本在跑的東西都沒了。選了桌面版**而且**開了
[Claude Code 設定](#claude-code)時，`install.sh` 也會一併設好在那裡接回 Claude Code
（檔案在 `claude/herdr-app/`）：

- `hc-claude-session.sh`，連到 `~/.claude/hooks/`：Claude Code 的 hook。
  `SessionStart` 時把 session id 標在終端機上；`/exit` 或登出造成的 `SessionEnd`
  會清掉標記，所以自己關掉的 session 不會被接回來。它的兩個項目會加進
  `~/.claude/settings.json`（沒有才加，你其他的 hook 都保留）。
- `hc-claude-restore`，連到 `~/.local/bin/`：在每個「還有標記、程式已經沒了、停在空
  shell、逐字稿還在」的終端機裡打 `claude --resume <id>`。`--dry-run` 只列出會做什麼。
- `hc-claude-restore.service`（Linux）連到 `~/.config/systemd/user/` 並 enable，或
  `local.hc-claude-restore.plist`（macOS）複製到 `~/Library/LaunchAgents/`：登入時執行
  一次。`install.sh` 不會啟動它們，否則會馬上往你的終端機裡打字。

兩者都需要 `jq`，不在 herdr-core 裡時 hook 什麼都不做。沒開 Claude 設定時，這次執行只會
提醒你這個功能需要 `--claude`。開著 Claude 設定取消桌面版時，會移除這些連結、
LaunchAgent、unit 的 enable 與那兩個 hook 項目；`--no-claude` 則原封不動。

## Ghostty

| Key | Action |
| --- | --- |
| `Cmd + C` / `Cmd + V` | 複製 / 貼上 |
| `Ctrl + Insert` | 複製到剪貼簿 |
| `Shift + Insert` | 從剪貼簿貼上 |
| `Cmd + ,` | 開啟設定檔 |
| `Cmd + Shift + ,` | 重新載入設定 |
| `Cmd + Shift + O` / `Ctrl + Alt + O` | 切換背景透明度 |

`Ctrl + Insert` / `Shift + Insert` 是為了 Omarchy：Hyprland 會攔下 `Super + C` /
`Super + V`，對終端機視窗改送這兩組按鍵，所以必須明確綁定（Ghostty 在 Linux 的預設
是把 `Shift + Insert` 綁到滑鼠反白的 primary selection，不是剪貼簿）。

`Ctrl + Alt + O` 是 `Cmd + Shift + O` 的 Linux 版：在 Omarchy 上
`Super + Shift + O` 是開 Obsidian，會先被 Hyprland 攔走，根本進不到終端機。

Ghostty 在 Linux 是單一 instance，改完設定檔要完全重啟才會套用新鍵位：關掉所有
Ghostty 視窗再重新開啟。

字級跟螢幕走，所以不放在共用設定檔裡。寫在 `~/.config/ghostty/local`（已 gitignore，
由 `config-file = ?local` 載入）：Mac Retina 用 `font-size = 19`，1080p 的 Linux 用
`font-size = 11`。

## Zsh

| Key | Action |
| --- | --- |
| `jk` *(insert)* | 回到 normal mode（vi-mode） |
| `Ctrl + P` | 往前搜尋歷史指令（前綴比對） |
| `Ctrl + N` | 往後搜尋歷史指令（前綴比對） |
| `t` *(command)* | 連接／建立 tmux session `main` |

## Herdr

Prefix 為 **`Ctrl + S`**，與下方 tmux 一致，兩邊肌肉記憶不用切換。
綁定的來源對應寫在 `herdr/config.toml` 每個設定上方的 `# tmux:` 註解裡。

| Key | Action |
| --- | --- |
| `<prefix> \|` | Split pane 左右 |
| `<prefix> _` | Split pane 上下 |
| `<prefix> c` | 新增 tab |
| `<prefix> ,` | Rename tab |
| `<prefix> r` | 進入 resize 模式（再用 `h/j/k/l` 調整，`Esc` 離開） |
| `<prefix> R` | Reload `config.toml` |
| `Ctrl + h / j / k / l` | 切換 pane（不需 prefix） |
| `<prefix> [` | 進入 copy mode |
| `Alt + 1` ~ `Alt + 9` | 直接切換到第 N 個 tab |

與 tmux 的兩處差異：

- **Resize 是「模式」不是連按**。tmux 是 `<prefix>` 後連按 `h/j/k/l`；herdr 是
  `<prefix> r` 進入模式後再調整，`Esc` 離開。連帶地 reload 從 tmux 的
  `<prefix> r` 移到 `<prefix> R`（herdr 預設）。
- **Session 存檔不需要按鍵**。tmux-resurrect 的 `<prefix> Ctrl+S` / `Ctrl+R`
  由 herdr 的 server/client 架構原生取代。

切換 pane 的 `Ctrl + h/j/k/l` 不需要 prefix，與原本 vim-tmux-navigator 的手感相同。

## Tmux

Prefix 已從預設 `Ctrl+B` 改為 **`Ctrl + S`**。以下 `<prefix>` 代表按一次 prefix 後再按的鍵。

| Key | Action |
| --- | --- |
| `<prefix> \|` | Split pane 左右 |
| `<prefix> _` | Split pane 上下 |
| `<prefix> h / j / k / l` | Resize pane（可連按） |
| `<prefix> r` | Reload `tmux.conf` |
| `<prefix> Ctrl + S` | 儲存 session（tmux-resurrect） |
| `<prefix> Ctrl + R` | 還原 session（tmux-resurrect） |
| `Ctrl + h / j / k / l` | Seamless 切換 vim/tmux 窗格（vim-tmux-navigator） |
| `v` *(copy-mode)* | 開始選取 |
| `y` *(copy-mode)* | 複製選取內容 |

## Neovim

Leader 為 `<space>`（LazyVim 預設）。

### 一般

| Key | Action |
| --- | --- |
| `jk` *(insert)* | 離開 insert mode |
| `<leader>nh` | 清除搜尋高亮 |

### 視窗 / 分割

| Key | Action |
| --- | --- |
| `<leader>sv` | 垂直分割 |
| `<leader>sh` | 水平分割 |
| `<leader>se` | 平均分配分割大小 |
| `<leader>sx` | 關閉目前分割 |

### Buffers（BufferLine）

| Key | Action |
| --- | --- |
| `Tab` | 下一個 buffer |
| `Shift + Tab` | 上一個 buffer |
| `Ctrl + P` | 挑選 buffer |
| `<leader>X` | 關閉目前 buffer |
| `<leader>A` | 關閉除目前以外的所有 buffer |

### Treesitter（漸進式選取）

| Key | Action |
| --- | --- |
| `S` | 開始／擴大選取範圍 |
| `Backspace` | 縮小選取範圍 |

### 測試（Neotest）

| Key | Action |
| --- | --- |
| `]n` / `[n` | 下一個／上一個測試 |
| `]N` / `[N` | 下一個／上一個**失敗**的測試 |

### Rust（crates.nvim）

| Key | Action |
| --- | --- |
| `<leader>cf` | Crate features 彈出視窗 |
| `<leader>cd` | Crate dependencies 彈出視窗 |
| `<leader>cH` | 開啟 crate 首頁 |
| `<leader>cG` | 開啟 crate repository |
| `<leader>cD` | 開啟 crate 文件 |
| `<leader>cC` | 在 crates.io 開啟 |
