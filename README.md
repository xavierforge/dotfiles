[English](./README.md) | [繁體中文](./README.zh-TW.md)

# Install

Clone to your home folder, then run the bootstrap script:

```bash
git clone https://github.com/xavierforge/dotfiles.git ~/dotfiles
cd ~/dotfiles
./install.sh
```

> Make sure your login shell is **zsh** (`echo $SHELL`). If it isn't, switch
> with `chsh -s "$(command -v zsh)"` and reopen the terminal, otherwise
> `.zshrc` never loads. macOS already defaults to zsh; many Linux distros don't.

`install.sh` links every config with GNU Stow and checks that every tool these
configs need is actually installed. Anything missing is listed by name, together
with the exact install command for this machine's package manager (Homebrew,
apt, pacman, dnf, zypper or apk), and the script offers to run it for you:

```
▶  Checking dependencies
⚠️  Missing tools: stow zsh fd chafa
   sudo apt-get update && sudo apt-get install -y stow zsh fd-find chafa
Install them now with apt? [Y/n]
```

Answer `n` and nothing is installed; the configs are linked either way. Whatever
is still missing gets listed again at the very end of the run, so the list never
scrolls off the screen. It never installs a package manager for you.

```bash
./install.sh --install-deps      # install what's missing without asking
./install.sh --no-install-deps   # only report, never install
```

`DOTFILES_INSTALL_DEPS=<yes|no|ask>` does the same for scripted runs. A run with
no terminal attached (piped, CI) never installs anything on its own, it just
prints the commands.

`~/.ssh/config` is not part of this repo. If it (or a file under
`~/.ssh/config.d/`) sets a `ControlPath` inside `~/.ssh/sockets/`, written as
`~/.ssh/sockets/...` or `%d/.ssh/sockets/...`, `install.sh` creates that
directory (mode `700`) when it isn't there yet: ssh never creates it on its own,
so on a fresh machine every connection would fail with
`unix_listener: cannot bind to path`. Without such a setting `~/.ssh` is left
untouched.

> If Stow complains that a target already exists (e.g. you already have a
> `~/.zshrc`), back up or remove that file first. Stow won't overwrite files
> it didn't create.

### Choosing herdr, tmux and the desktop app

This repo carries configs for both terminal multiplexers and for the
[Herdr desktop app](#herdr-desktop-app), and links only what you pick. The three
are independent toggles, so combine the flags freely:

```bash
./install.sh --herdr              # herdr only (the default on a fresh machine)
./install.sh --tmux               # tmux only
./install.sh --herdr --tmux       # both multiplexers (--both is the same, kept for old scripts)
./install.sh --herdr-app          # the desktop app only
./install.sh --herdr-app --tmux   # any other combination
```

A plain `./install.sh` keeps whatever is already linked, so running it as an
updater never changes your setup. That includes the desktop app on machines
where older versions linked it automatically. On a fresh machine it asks (one
question, several answers allowed, e.g. `1,3`), and falls back to herdr when
there is no terminal to ask on. `DOTFILES_MUX` takes the same names as a comma
list for scripted runs, e.g. `DOTFILES_MUX=herdr-app,tmux` (`both` still means
herdr and tmux); a flag wins over the variable.

Passing any of these flags means "exactly this set": whatever you leave out is
unlinked, so `--herdr` on a machine with herdr and tmux drops tmux. No flag
means "keep the current setup".

The desktop app has a keymap only for Omarchy and macOS. Choosing it anywhere
else prints a warning and skips it (nothing of it is linked or unlinked); when
it was the only choice the run stops without changing anything.

Switching is non-destructive: it only removes symlinks that point into this
repo. Your tmux plugins, herdr session files, the desktop app's own files, and
any real config file are left alone. A multiplexer you didn't pick is simply
skipped in the Brewfile, so it never gets installed.

### macOS
Install [Homebrew](https://brew.sh/) once, then `./install.sh` handles the rest
(the Brewfile also pulls in Ghostty and the Nerd Font on macOS).

### Linux
Homebrew is not required: `./install.sh` uses the distro's own package manager
(apt, pacman, dnf, zypper or apk) and asks before installing anything. To do it
by hand instead:

```bash
# Debian/Ubuntu
sudo apt install stow git zsh neovim tmux fzf ripgrep fd-find tree chafa zoxide
# Arch
sudo pacman -S stow git zsh neovim tmux fzf ripgrep fd tree chafa zoxide
```

(Drop `tmux` if you use herdr; the script only checks for the multiplexer you
picked.)

Notes:
- `stylua` and `uv` aren't in most distro repos, so the script only prints their
  commands: `cargo install stylua` and the
  [uv installer](https://docs.astral.sh/uv/).
- `herdr` isn't packaged by distros either. With Homebrew it comes from the
  Brewfile; without it the script offers to run
  `curl -fsSL https://herdr.dev/install.sh | sh` (see [Herdr](#herdr) below).
- On Debian/Ubuntu the `fd` binary is named `fdfind`. The script detects either
  name and, when only `fdfind` exists, links it to `~/.local/bin/fd` so the fzf
  integration finds it (`.zshrc` already puts that directory on `PATH`).

After linking, `install.sh` lists what only you can set (git identity, `gh`
login, login shell, p10k, fonts...) under "Left for you". It never sets those
itself. Letting an agent do the install? [AGENTS.md](./AGENTS.md) tells it what
to ask you.

# Update

```bash
cd ~/dotfiles
git pull
./install.sh          # re-links new files + offers any new Brewfile deps
                      #   (keeps your current herdr/tmux/herdr-app choice)
```

Other handy commands:

```bash
brew update && brew upgrade   # upgrade all Homebrew packages (macOS)
brew bundle cleanup           # list packages no longer in the Brewfile
                              #   add --force to actually uninstall them
stow --target ~/.config -D .  # unlink everything (reverse of install)
```

# Tmux plugins (TPM)

Only relevant if you picked `tmux`. Tmux plugins are managed by
[TPM](https://github.com/tmux-plugins/tpm) and are **not** tracked in this repo.
After the configs are linked, set it up once:

```bash
# 1. Clone TPM into the location tmux.conf expects
git clone https://github.com/tmux-plugins/tpm ~/.tmux/plugins/tpm
```

2. Start tmux, then press `<prefix> + I` (prefix is `Ctrl + S`) to install every
   plugin listed in `tmux.conf`. Use `<prefix> + U` to update them later.

# Herdr

[Herdr](https://herdr.dev) is the terminal workspace manager that is gradually
replacing tmux here. Its config is `herdr/config.toml`, and `install.sh --herdr`
links it to the path herdr reads: `~/.config/herdr/config.toml`.

Herdr is managed by Homebrew (it lives in the Brewfile), so upgrade with
`brew upgrade herdr`. Do **not** use the built-in `herdr update`: that
self-updater is meant for the copy the official install script places in
`~/.local/bin/herdr`, and it will overwrite the brew-managed one. For the same
reason, the preview channel (`herdr channel set preview`) isn't reachable via
brew, which only tracks stable. If you really want preview, switch back to the
official installer:

```bash
curl -fsSL https://herdr.dev/install.sh | sh
```

After changing the config, reload the running server (no need to restart
sessions):

```bash
herdr server reload-config
```

The theme is left at herdr's own default (Catppuccin, dark) and `auto_switch`
has to stay off (`false` is the default). Ghostty is pinned to Catppuccin
Frappe, so turning `auto_switch` on would follow the macOS appearance and swap
the herdr theme to latte (light) underneath a dark terminal.

> `~/.config/herdr/` also holds the socket, the logs, and `session.json`, so
> `install.sh` first creates that real directory with `mkdir -p` and lets Stow
> link only `config.toml`. Without that step, Stow would fold the whole
> directory into a single symlink pointing at this repo on a fresh machine, and
> runtime files would get written into your dotfiles.

# Claude Code

`claude/settings.json` holds the user-level
[Claude Code](https://code.claude.com/docs/en/settings) settings that should be
the same on every machine. It is a baseline, not the whole file: `install.sh`
merges it into `~/.claude/settings.json` with `jq` (and creates the file when
there is none yet). Keys in the repo win, keys that exist only on the machine
(`model`, `modelSettings`, the status line, extra plugins) are left alone, and
nothing is symlinked, so Claude Code's own writes never show up as repo changes.
To roll out a change, edit the repo file and re-run `./install.sh`.

The reason it exists is the `attribution` block: with `commit` and `pr` set to
`""` and `sessionUrl` to `false`, Claude Code stops appending
`Co-Authored-By: Claude` trailers to commits and the "Generated with Claude
Code" footer to PRs on a fresh machine too. (`includeCoAuthoredBy` is the
deprecated old name of that switch.)

What else is in it:

- `cleanupPeriodDays: 3650`: keep session transcripts (and `/resume` history)
  for ten years instead of the default 30 days.
- `enabledPlugins` + `extraKnownMarketplaces`: skill-creator, rust-analyzer-lsp
  and codex, plus the `openai-codex` marketplace codex comes
  from.
- `skipDangerousModePermissionPrompt`, `theme`, `agentPushNotifEnabled`: skip the
  bypass-permissions confirmation, dark theme, push notifications to the phone.

Deliberately left out as machine-specific: `model`, `modelSettings` (effort per
model), `remoteControlAtStartup`, the coralline `statusLine`, and the `CLAUDE_CODE_ENABLE_FUNCTION_HOOKS`
env var that `retrovis-mod` needs.

This whole section is personal, so it is opt-in: `./install.sh --claude` (or
`DOTFILES_CLAUDE=yes`). Once `~/.claude/CLAUDE.md` links into this repo, plain
re-runs keep it on; `--no-claude` skips it for one run.

`agents/AGENTS.md` (the global rules, with `agents/upstream.md` beside it) is symlinked to `~/.claude/CLAUDE.md`; `claude/CLAUDE.md` is only a link to it, so machines still linked to the old path keep working until the next `./install.sh`. When Codex is installed (`~/.codex` exists or `codex` is on PATH), the same file is linked to `~/.codex/AGENTS.md`; on Omarchy that replaces only its link to the shared `~/.agents/AGENTS.md` stub (the old target is printed, the stub and other tools' links stay), and a later run warns if an Omarchy update put that link back. The
skills and agent roles come from [xavierforge/skills](https://github.com/xavierforge/skills):
`install.sh` clones it to `~/playground/skills` (override with
`DOTFILES_SKILLS_DIR`), fast-forwards it when it is a clean `main`, and links each
skill into `~/.claude/skills` and each role into `~/.claude/agents`. A real file
in the way is backed up first. So syncing a machine is `git pull` here, then
`./install.sh`.

Hooks are not in `claude/settings.json`. The merge is `jq`'s recursive object
merge, which replaces arrays whole, so a hook list there would wipe the
machine's own hooks. Each set of hooks is a fragment instead, applied after the
merge entry by entry (matched by command): added when missing if its toggle is
picked, removed if it is not, and your own entries are never touched.

- `claude/herdr/hooks.json`, with herdr picked: the herdr integration's
  `SessionStart` hook, reporting agent state to the herdr pane. The script it
  runs, `~/.claude/hooks/herdr-agent-state.sh`, is written by
  `herdr integration install claude` and is **not** tracked here; until it
  exists the hook fails harmlessly at startup (the run reminds you).
- `claude/herdr-app/hooks.json`, with the desktop app picked: the
  [session restore](#claude-session-restore) hooks.
- `claude/commit-prose/hooks.json`, always: a `PostToolUse` hook on Bash. After
  a `git commit` it reads the message just written and, when the body is
  hard-wrapped at a column width, tells the agent to amend it. A repository
  whose recent commits are mostly wrapped keeps that style and is left alone;
  `git config hooks.commitProse skip` or `check` overrides this. The script,
  `check-commit-message.sh`, is linked to `~/.claude/hooks/` and needs `jq`.
  It also reports an en or em dash in the message.

Permission rules are arrays as well, so they are kept in
`claude/permissions.json` and added one by one when missing, never removed:
a prompt before `gh pr merge`, `gh pr ready` and a forced `git push`, and no
reading of `.env` files. A push written another way (`git -C . push`) or a
`cat .env` in the shell is not matched; these rules are a floor, not a wall.

> Older versions put the herdr hook in the baseline, so every machine merged
> it. On a machine without herdr, the next `--claude` run removes it. Paths
> inside these files use `$HOME` so they work on macOS and Linux.

# Other tools

Herdr and tmux are installed only when picked (see
[Choosing herdr, tmux and the desktop app](#choosing-herdr-tmux-and-the-desktop-app));
everything else is always installed.

- [Herdr](https://herdr.dev) (terminal workspace manager, gradually replacing tmux)
- [Ghostty](https://ghostty.org/)
  - [MonaspiceNe Nerd Font](https://www.nerdfonts.com/font-downloads) (Monaspace Neon, required for p10k icons)
  - [GenSekiGothic2 TW](https://github.com/ButTaiwan/genseki-font) (源石黑體, the CJK fallback, so Han glyphs use Taiwanese forms; on Linux, unpack the release ttc files into `~/.local/share/fonts`)
- [Zsh](https://www.zsh.org/)
  - [zinit](https://github.com/zdharma-continuum/zinit)
  - [Powerlevel10k](https://github.com/romkatv/powerlevel10k)
  - [zoxide](https://github.com/ajeetdsouza/zoxide)
  - [fzf](https://github.com/junegunn/fzf)
  - [uv](https://github.com/astral-sh/uv) (optional)
  - [tree](https://formulae.brew.sh/formula/tree) (optional)
- [Tmux](https://github.com/tmux/tmux)
  - [tpm](https://github.com/tmux-plugins/tpm) (plugin manager)
- [NeoVim](https://neovim.io/)
  - [chafa](https://hpjansson.org/chafa/) (required for dashboard image rendering)
  - [markdown-preview.nvim](https://github.com/iamcco/markdown-preview.nvim) (markdown preview in the browser, pulled in by LazyVim's markdown extra; over ssh it switches to tunnel mode, see [Remote markdown preview (ssh)](#remote-markdown-preview-ssh))
- [Omarchy](https://omarchy.org/) (only `hypr/bindings.lua` and `fcitx5/config`,
  linked only when Omarchy is detected; see [Hyprland / Omarchy](#hyprland--omarchy))
  - [ydotool](https://github.com/ReimuNotMoe/ydotool) (required for scroll mode, `Super + '`)

# Remote markdown preview (ssh)

When Neovim runs on a host you reached over ssh, `markdown-preview.nvim`
switches to tunnel mode automatically (it checks `SSH_CONNECTION`; a local
Neovim is unaffected): the preview server binds to `127.0.0.1:8765` on the
remote only, and the preview url is written to `~/.cache/mkdp-url` there.

1. Open a tunnel from your local machine (the port must match the remote):

   ```sh
   ssh -L 8765:127.0.0.1:8765 <ssh-host>
   ```

2. Run `:MarkdownPreview` on a markdown buffer in the remote Neovim.
3. In another local terminal run `mdp <ssh-host>` (a function from `.zshrc`).
   It reads the url over ssh and opens it in your default browser. For a host
   you use often, `export MDP_HOST=<ssh-host>` and then just run `mdp`.

To use a different port, set `MKDP_PORT` on the remote and use the same number
in the `-L` flag of step 1.

# Clipboard over ssh (OSC 52)

Yanking in a Neovim you reached over ssh (`y`, `yy`, and friends) ends up in the
clipboard of the machine in front of you. LazyVim clears `clipboard` when
`SSH_CONNECTION` is set, so `nvim/lua/config/options.lua` puts it back to
`unnamedplus` and wires it to Neovim's built-in OSC 52 provider: the copy leaves
as a terminal escape sequence instead of dying on the remote host. tmux forwards
it because `tmux.conf` sets `set -s set-clipboard on` (the default `external`
only forwards tmux's own copies, not the OSC 52 an app inside a pane writes),
and Ghostty on the local side hands it to the system clipboard. A tmux copy-mode
yank (`v` then `y`) on the remote reaches the local clipboard the same way. OSC
52 is terminal-agnostic; a terminal without it just ignores the sequence and
yanking inside Neovim keeps working.

Pasting does not travel the same road. `p` in the remote Neovim reads Neovim's
own register, because the OSC 52 *read* is deliberately left unused: terminals
handle "let the program read my clipboard" inconsistently (some ask every time,
some refuse, some don't implement it). To paste what is on the local clipboard,
use the terminal's own paste shortcut (`Cmd + V` on macOS, `Super + V` or
`Shift + Insert` on Omarchy).

# Keybindings

Only the customized bindings are listed. Native LazyVim / Ghostty / Tmux /
Herdr defaults are not repeated here.

## Hyprland / Omarchy

Only linked on an Omarchy machine (`install.sh` checks for `/usr/share/omarchy`,
or `$OMARCHY_PATH`, and skips `hypr/` and `fcitx5/` everywhere else). Omarchy's default
`Super + arrow` bindings stay as they are; these add Vim's `h/j/k/l` on top.
Plain `Super + H/J/K/L` is avoided on purpose: Windows intercepts some Super
combos (`Win + L` locks Windows), so `Shift` is added.

| Key | Action |
| --- | --- |
| `Super + Shift + H / J / K / L` | Focus window left / down / up / right |
| `Super + Ctrl + Shift + H / J / K / L` | Swap window left / down / up / right |
| `Ctrl + Space` | Toggle Chinese (Zhuyin) / English input (`Super + I` still works) |
| `Super + Ctrl + Return` | Open or focus the [Herdr desktop app](#herdr-desktop-app) (Omarchy's default opens herdr in a terminal; kept when the app is not installed) |
| `Super + Shift + A` | Open or focus the ChatGPT desktop app (Omarchy's default opens the chatgpt.com web app; kept when the app is not installed) |
| `Super + '` | Scroll mode: `j / k` a notch, `d / u` half a page, `h / l` sideways; `Esc`, `q` or `Super + '` leaves |

After editing, apply and validate with `hyprctl reload && hyprctl configerrors`.

`Ctrl + Space` takes both halves: `fcitx5/config` adds it to the trigger keys,
and `hypr/bindings.lua` drops Omarchy's terminal binding that only switches back
to English on `Ctrl + Space` (it exists for a tmux prefix; herdr's prefix is
`Ctrl + S`, so nothing clashes). When Omarchy reconfigures input methods it strips
`Control+space` from fcitx5 and replaces the link with a real file; if that
happens, re-run `./install.sh`, then `fcitx5-remote -r`.

Scroll mode sends wheel events to the window under the cursor through
[ydotool](https://github.com/ReimuNotMoe/ydotool). On Omarchy, `install.sh`
treats `ydotool` as a required tool and enables its user service
(`ydotool.service`). The daemon also needs your account in the `input` group,
which the script never sets, because it lets every program you run read raw
input devices; the `[ydotool]` reminder gives the command
(`sudo usermod -aG input "$USER"`), and it takes effect after a reboot.

### Herdr desktop app

`herdr-app/` holds the hand-written parts of the
[Herdr](https://herdr.dev) desktop app's config, linked into
`~/.config/herdr-app/` when you pick it (`--herdr-app`, Omarchy and macOS only):

- `keys.linux.json` and `keys.macos.json`: the two keymaps. `install.sh` links
  the matching one as `keys.json` (stow skips both via `.stow-local-ignore`).
  The Linux one is Herdr's default keys plus `Ctrl + h/j/k/l` to move between
  panes and `Ctrl + S` as a tmux-style prefix. The macOS one is Herdr's macOS
  default keys (Cmd based) plus `Ctrl + h/j/k/l`, `Option + 1..9` to pick a
  tab, and the same `Ctrl + S` prefix.
- `mods/prefix/`: the prefix popup. Press `Ctrl + S`, then one key (`|` and
  `_` split, `c` new tab, `1` to `9` pick a space, `r` resize mode, ...).
  `Ctrl + S` then `M` goes to a machine: the space you last left there, else
  its first one; it opens a new space only when the machine has none.
  Edit the `BINDINGS` table at the top of `main.js` to change them; the
  popup's hints are built from it.
- `mods/space-toggle/`: ``Alt + ` `` (``Option + ` `` on macOS) goes back to
  the space shown before this one, like `Alt + Tab`; press it again to
  return. The mod lives in a hidden kept window, so turn it on once per
  layout from the command palette ("Space toggle: on / off").
- `layouts/glass.json`: an optional copy of the default layout with an 80%
  opaque background. The app keeps starting on its own layout; switch to this
  one with `Ctrl + Shift + L` on Linux and `Cmd + Shift + L` on macOS. Its
  colours are fixed dark hex values, so it pins the dark `graphite` theme and
  stays dark when the system is in light mode; change both `theme` and
  `colors` in the file for a light or different look.

On Omarchy, `hypr/bindings.lua` also tags the app's window as a terminal, so
`Super + C` / `Super + V` copy and paste in it the way they do in Ghostty.

Everything else in `~/.config/herdr-app/` is written by the app and stays
out of this repo. Editing `keys.linux.json` or `keys.macos.json` by hand means new default shortcuts
from later Herdr releases have to be added by hand too.

#### Claude session restore

The app runs every terminal through herdr-core (`hc`). After a reboot each
kept terminal comes back as a plain shell in its last folder, and whatever ran
in it is gone. With the desktop app picked **and** the
[Claude Code setup](#claude-code) on, `install.sh` also sets up resuming Claude
Code there (files in `claude/herdr-app/`):

- `hc-claude-session.sh`, linked to `~/.claude/hooks/`: a Claude Code hook. On
  `SessionStart` it labels the terminal with the session id; on `SessionEnd`
  after `/exit` or a logout it clears the label, so sessions you quit on purpose
  stay closed. Its two entries are added to `~/.claude/settings.json` (only
  when missing; your other hooks are kept).
- `hc-claude-restore`, linked to `~/.local/bin/`: types `claude --resume <id>`
  into each terminal that still carries a label, lost its programs, sits at a
  bare shell, and whose transcript still exists. `--dry-run` shows what it
  would do.
- `hc-claude-restore.service` (Linux), linked to `~/.config/systemd/user/` and
  enabled, or `local.hc-claude-restore.plist` (macOS), copied to
  `~/Library/LaunchAgents/`: runs it once at login. Neither is started by
  `install.sh`, since that would type into your terminals right away.

Both need `jq`, and the hook stays silent outside herdr-core. Without the Claude
setup the run only reminds you that this needs `--claude`. Dropping the desktop
app (with the Claude setup on) removes these links, the LaunchAgent, the unit's
enablement and the two hook entries; `--no-claude` leaves them as they are.

## Ghostty

| Key | Action |
| --- | --- |
| `Cmd + C` / `Cmd + V` | Copy / Paste |
| `Ctrl + Insert` | Copy to clipboard |
| `Shift + Insert` | Paste from clipboard |
| `Cmd + ,` | Open config |
| `Cmd + Shift + ,` | Reload config |
| `Cmd + Shift + O` / `Ctrl + Alt + O` | Toggle background opacity |

`Ctrl + Insert` / `Shift + Insert` are there for Omarchy: Hyprland intercepts
`Super + C` / `Super + V` and delivers them to terminal windows as those two
combinations instead, so they have to be bound explicitly (Ghostty's Linux
default maps `Shift + Insert` to the primary selection, not the clipboard).

`Ctrl + Alt + O` is the Linux counterpart of `Cmd + Shift + O`: on Omarchy,
`Super + Shift + O` opens Obsidian and never reaches the terminal, because
Hyprland grabs it first.

On Linux, Ghostty runs as a single instance, so a keybind change only takes
effect after a full restart: close every Ghostty window and start it again.

Font size is not in the shared config because it depends on the display.
Put it in `~/.config/ghostty/local` (gitignored, loaded via `config-file = ?local`):
`font-size = 19` on a Retina Mac, `font-size = 11` on a 1080p Linux box.

## Zsh

| Key | Action |
| --- | --- |
| `jk` *(insert)* | Exit to normal mode (vi-mode) |
| `Ctrl + P` | History search backward (prefix match) |
| `Ctrl + N` | History search forward (prefix match) |
| `t` *(command)* | Attach/create tmux session `main` |

## Herdr

The prefix is **`Ctrl + S`**, the same as tmux below, so the muscle memory
carries over between them. Each binding's tmux origin is recorded in the
`# tmux:` comment above it in `herdr/config.toml`.

| Key | Action |
| --- | --- |
| `<prefix> \|` | Split pane left/right |
| `<prefix> _` | Split pane top/bottom |
| `<prefix> c` | New tab |
| `<prefix> ,` | Rename tab |
| `<prefix> r` | Enter resize mode (then `h/j/k/l` to adjust, `Esc` to leave) |
| `<prefix> R` | Reload `config.toml` |
| `Ctrl + h / j / k / l` | Switch pane (no prefix needed) |
| `<prefix> [` | Enter copy mode |
| `Alt + 1` ~ `Alt + 9` | Jump straight to tab N |

Two differences from tmux:

- **Resize is a mode, not a repeated press.** In tmux you hit `<prefix>` and
  then repeat `h/j/k/l`; in herdr you enter the mode with `<prefix> r`, adjust,
  then leave with `Esc`. As a knock-on effect, reload moves from tmux's
  `<prefix> r` to `<prefix> R` (the herdr default).
- **Saving a session needs no keybinding.** tmux-resurrect's
  `<prefix> Ctrl+S` / `Ctrl+R` are natively replaced by herdr's server/client
  architecture.

Pane switching with `Ctrl + h/j/k/l` needs no prefix, exactly like
vim-tmux-navigator.

## Tmux

The prefix is changed from the default `Ctrl+B` to **`Ctrl + S`**. Below,
`<prefix>` means the key pressed after a single prefix press.

| Key | Action |
| --- | --- |
| `<prefix> \|` | Split pane left/right |
| `<prefix> _` | Split pane top/bottom |
| `<prefix> h / j / k / l` | Resize pane (repeatable) |
| `<prefix> r` | Reload `tmux.conf` |
| `<prefix> Ctrl + S` | Save session (tmux-resurrect) |
| `<prefix> Ctrl + R` | Restore session (tmux-resurrect) |
| `Ctrl + h / j / k / l` | Seamless vim/tmux pane switching (vim-tmux-navigator) |
| `v` *(copy-mode)* | Begin selection |
| `y` *(copy-mode)* | Copy selection |

## Neovim

Leader is `<space>` (the LazyVim default).

### General

| Key | Action |
| --- | --- |
| `jk` *(insert)* | Exit insert mode |
| `<leader>nh` | Clear search highlights |

### Windows / Splits

| Key | Action |
| --- | --- |
| `<leader>sv` | Split vertical |
| `<leader>sh` | Split horizontal |
| `<leader>se` | Equalize splits |
| `<leader>sx` | Close current split |

### Buffers (BufferLine)

| Key | Action |
| --- | --- |
| `Tab` | Next buffer |
| `Shift + Tab` | Previous buffer |
| `Ctrl + P` | Pick buffer |
| `<leader>X` | Close current buffer |
| `<leader>A` | Close all buffers except current |

### Treesitter (incremental selection)

| Key | Action |
| --- | --- |
| `S` | Start / expand selection |
| `Backspace` | Shrink selection |

### Tests (Neotest)

| Key | Action |
| --- | --- |
| `]n` / `[n` | Next / previous test |
| `]N` / `[N` | Next / previous **failed** test |

### Rust (crates.nvim)

| Key | Action |
| --- | --- |
| `<leader>cf` | Crate features popup |
| `<leader>cd` | Crate dependencies popup |
| `<leader>cH` | Open crate homepage |
| `<leader>cG` | Open crate repository |
| `<leader>cD` | Open crate documentation |
| `<leader>cC` | Open on crates.io |
