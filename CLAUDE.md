# nix-config

nix-darwin config for macOS, user `kg`, home `/Users/kg`.

## Structure
- `darwin/default.nix` — system config: user, packages, fonts; imports the modules below
- `darwin/nix.nix`, `darwin/homebrew.nix`, `darwin/macos-defaults.nix`, `darwin/app-aliases.nix` —
  one nix-darwin module per concern (Nix daemon, Homebrew, `system.defaults`, Spotlight aliases)
- `darwin/casks.nix` — Homebrew casks list (read by `darwin/homebrew.nix`)
- `darwin/home.nix` — import list of the macOS-only home-manager modules
- `darwin/programs/<name>.nix` — one module per macOS-only program (iterm2, vscode,
  pkg-update-check); data files sit next to it (`programs/iterm2/`)
- `darwin/dock/` — dock config
- `darwin/programs/meeting-daemon.nix` + `meeting-daemon/` — Swift meeting alarm / Meet auto-join
  daemon (`md`, `md-install`, …), which also pops up silently every 5 min about invites you
  haven't answered (`md unanswered`, `md mute`/`unmute <title>`). `md skip` / `md unskip` pick
  (with gum) single occurrences today to leave alone. `md stop <N>m` / `<N>h` pauses it
  (bare `md stop` unloads it). Core logic tests run in the package's checkPhase (a plain test
  executable: nixpkgs' Swift has no xctest runner or swift-testing plugin). Every rebuild of the
  binary changes its ad-hoc signature, so macOS re-asks for Calendar/Automation access.
- `darwin/programs/slack-daemon.nix` + `slack-daemon/` — Python Slack triage daemon (`slackd`): unread
  messages → newest Claude Haiku → 🔴 notification; a random 👀 👍 👌 ✅ 👁️ on addressed messages
  unread for 2 min. Uses your own Slack web session (xoxc token + `d` cookie, read from a throwaway
  browser profile over DevTools), not an approved app. The session lives in the login Keychain,
  never in the store. Claude is called with the `ant` CLI's OAuth login (`slackd ant-login`, the
  `anthropics/tap/ant` cask), not an API key. Address terms are in the module; tests run in checkPhase.
- `nixos/default.nix` — bare-metal NixOS config (X11, disko, bootloader)
- `wsl/default.nix` — NixOS-WSL config (no bootloader/X11/disko)
- `wsl/home.nix`, `wsl/packages.nix` — WSL-specific home-manager config and packages
- `shared/packages.nix` — nixpkgs packages shared across all targets
- `shared/home.nix` — import list of the shared home-manager modules
- `shared/programs/<name>.nix` — one module per program (git, zsh, tmux, vim, …);
  long plain-text config sits next to it (`zsh/init.zsh`, `vim/vimrc`, `tmux/tmux.conf`)
- `shared/programs/zsh-completions.nix` + `zsh-completions/` — zsh Tab completion for this
  config's own commands (`nadd`, `ns`, `nbs`, `clog`, `git backup-*`): one `_<command>` file each, on
  fpath via the profile's `share/zsh/site-functions`. A module that adds a command ships its
  own the same way (`_meeting-daemon`, `_slack-daemon` next to their scripts); those read their
  subcommands from the script's `help`, so only commands taking arguments need editing. Package
  names (`nadd`, `ns`) come from nadd's cache in `~/.cache/nadd`, never a live eval. A name zsh
  already claims (`ns`, by `_hosts`) needs a `compdef` in `initContent` to win.
- `shared/palette.nix` — Ayu colours used by lazygit, delta, ripgrep and lsd
- `shared/home-manager.nix`, `shared/nix-settings.nix`, `shared/nixpkgs.nix` — wiring,
  Nix daemon settings and nixpkgs config common to all targets
- `<target>/packages.nix` — that target's extras only; the shared list is added next to the import
- `flake.nix` — flake inputs/outputs

## Adding software
- **GUI macOS apps** → `darwin/casks.nix` (Homebrew cask). To also start one at login, write
  it as `{ name = "<cask>"; loginItem = "<Bundle Name>"; }` (the `.app` name under
  `/Applications`); `darwin/homebrew.nix` turns that into a `launchd.user.agents.login-item-<cask>`
  agent, so removing the entry removes both. The apps' own "launch at login" toggles stay off.
- **CLI tools / cross-platform** → `shared/packages.nix` (nixpkgs)
- **WSL-only packages** → `wsl/packages.nix`
- `nadd <name|github-url>` (`scripts/nadd.sh`) does the first two for you: it resolves the
  argument against the nixpkgs rev in `flake.lock` and the Homebrew cask API, appends it
  before the closing `]` of `shared/packages.nix` or `darwin/casks.nix`, and offers fuzzy
  suggestions (fzf) when nothing matches exactly. A GitHub link matches by homepage/source
  URL, falling back to the repo name. Flags: `--nix`/`--cask` force a source, `--login` adds
  a cask as a login item, `--switch` runs build-switch, `-v`/`--verbose` also prints the diff,
  the apply hint and Nix's own warnings. Lists are cached in `~/.cache/nadd`.
- **Casks from third-party taps** are written fully qualified (`"crmne/tap/spotifast"`). The tap
  itself must be a flake input, because nix-homebrew runs with `mutableTaps = false`: every input
  named `tap-*` (`flake = false`) becomes a nix-homebrew tap, named after the GitHub repo that
  `flake.lock` records for it (`tap-crmne-tap` → `crmne/homebrew-tap`). `nadd` does all of it: when
  a cask isn't in the official list it looks in `<owner>/homebrew-tap` for a GitHub link, or runs
  a GitHub code search (needs `gh`, logged in) for a bare name, and `<owner>/<tap>/<name>` names one
  directly. Picking one adds the input and runs `nix flake lock`.
- Apply on macOS: `nix run .#build-switch` (uses `path:.`, see Gotchas)
- Apply on WSL: `nix run .#build-switch`

## NixOS-WSL setup
The `nixosConfigurations.wsl` flake target is for NixOS running under WSL2.
It uses `nixos-wsl` (github:nix-community/NixOS-WSL) and omits bootloader, disko, and X11.
`bootstrap.sh` auto-detects WSL and uses the `wsl` target.

To install NixOS-WSL on a Windows machine:
1. Download the NixOS-WSL tarball from https://github.com/nix-community/NixOS-WSL/releases
2. `wsl --import NixOS C:\NixOS nixos-wsl.tar.gz --version 2`
3. `wsl -d NixOS`
4. Run bootstrap.sh from inside the NixOS-WSL instance

## Key facts
- Shell: zsh with powerlevel10k
- Homebrew casks currently: iterm2, visual-studio-code
- Nix GC (macOS only): weekly, Sunday 02:00, deletes >1 day old
- Experimental features: nix-command, flakes
- home-manager stateVersion: 23.11
- Updating: `nup` runs `nix flake update`; `nup --pins` also bumps every `fetchFromGitHub` pin
  marked `# nup --pins: follow main` (branch head) or `follow tags` (highest version tag) on the
  line above it, via `scripts/update-pins.sh` (`--check` for a dry run). The script is also
  packaged as `update-pins`, but `nup` runs the checkout's copy so unswitched edits apply. Unmarked pins and
  installed Homebrew casks are never updated by either. The bat ayu theme stays unmarked: upstream
  main has no `.tmTheme`.
- Checkout path: `flakeDir` in the `flake.nix` defaults (`~/repos/nix-config`, overridable in
  `host.nix`). It feeds `NH_FLAKE`, which `nup`/`cleanup` use — never hardcode the path.

## Bootstrapping a new machine
Run this single command on a fresh macOS or NixOS machine:
```
sh <(curl -L https://raw.githubusercontent.com/konst-gkinis/nix-config/main/bootstrap.sh)
```
The script installs Nix (if missing), clones the repo to `~/repos/nix-config`, prompts for
machine-specific values (user, name, email, hostname, timezone, etc.), writes a `host.nix` in
the repo root (including `flakeDir`, the checkout path), then runs `nix run ".#build-switch"`. The `host.nix` file is generated per-machine
and is gitignored — it must not be committed.

## Second git identity
`workGitDir` in the `flake.nix` defaults scopes a second GitHub account to a directory
(currently `~/workspace/portchain`; `null` emits nothing). A trailing slash is optional —
`shared/programs/git.nix` normalises it, which matters because git treats `gitdir:~/foo` as
"a repo at exactly that path" and only `gitdir:~/foo/` as "everything beneath it".

It adds a conditional include at the end of `~/.config/git/config`, so repos under that
directory additionally read `<dir>/.gitconfig` — a plain, machine-local file holding the
work `user.name` / `user.email` / `user.signingKey`. The identity itself is deliberately
*not* in this repo and needs no rebuild to change. A missing target file is a silent
no-op, so the pointer is safe to commit and ship to machines that have no work setup.

Git has no directory-inherited config of its own (it never walks up the tree looking
for one), so the pointer has to be global — that part cannot live outside home-manager.

GitHub refuses the same public key on two accounts, so the second account also needs
its own keypair. Simplest is `core.sshCommand = ssh -i <key> -o IdentitiesOnly=yes` in
`<dir>/.gitconfig`, so plain `git@github.com:` remotes work unchanged; the alternative is a
`Host` alias in `~/.ssh/config_external` (included from `shared/programs/ssh.nix`) with
`IdentitiesOnly yes`. For local verification of second-identity-signed commits,
`~/.config/git/allowed_signers` needs a second line mapping that email to that pubkey.

The directory is per machine: where the global identity is already work (`host.nix` email),
`host.nix` sets `workGitDir` to the *personal* directory instead (e.g. `~/repos`). `gh`
has no per-directory config, so a `<dir>/.envrc` exporting `GH_CONFIG_DIR` switches it
(repos with their own `.envrc` need `source_up`).

## Git config ownership
All global git config is home-manager's (`shared/programs/git.nix` → `~/.config/git/config`,
a nix store symlink). There is deliberately **no `~/.gitconfig`**; one existed
pre-Nix and silently overrode the generated `user.*`, since git reads both and
`~/.gitconfig` last. Don't recreate it.

Consequences:
- `git config --global ...` now fails with `could not lock config file` — with
  `~/.gitconfig` absent, git targets the store symlink. That's intended: global
  config changes belong in `shared/programs/git.nix`. Use `--local` for per-repo settings.
- Global ignores live in `programs.git.ignores` → `~/.config/git/ignore`. Don't set
  `core.excludesFile`; it would make git ignore that file entirely.
- `gpg.ssh.allowedSignersFile` is set declaratively; only the file's *contents* are
  machine-specific, written by `scripts/setup-signature-verification.sh` (which no
  longer writes the pointer).

## Git backup to the homelab
`git backup-init [name]` (`scripts/git-backup-init.sh`, packaged in `shared/packages.nix`, so
git finds it on PATH as a subcommand; no alias needed) adds a remote named `home` at
`pvegit:<name>.git` and pushes all branches and tags to it. `origin` is untouched, so a plain
`git push` still goes only to GitHub; back up with `git push home`. The `pvegit` SSH host is
in `programs.ssh.settings` in `shared/programs/ssh.nix`.
The server side (bare repos on the Proxmox host, created automatically on first push) is
documented in `git-backup.md` in the homelab repo. Your key must be in the pve `git`
user's `authorized_keys`: KG-air and RED are.

`git backup-clone [--full] [git-clone args...]` (`scripts/git-backup-clone.sh`, packaged the
same way) lists the backup's repos with `ssh pvegit list`, picks one with fzf and clones it
with `--depth=1` (`--full` drops that). Extra args go to `git clone`, e.g. a target dir.
`list` is a git-shell command on the server, since the `git` user has no normal shell.

## halp
`shared/halp.nix` generates the `halp` cheat sheet. It is self-maintaining — adding a
command does not require touching it:
- **Aliases** come from the final merged `programs.zsh.shellAliases` at build time, so an
  alias added in any module (or by a home-manager module, like lsd's `ls`/`ll`) is listed
  on its own. This is why aliases belong in `shellAliases` and not a raw `alias` line in
  `initContent` or `shared/programs/zsh/init.zsh` — a raw line is invisible to halp.
- **Functions** are discovered at run time from zsh's `functions_source`, which maps a
  function name to the file that defined it; anything defined in the generated `.zshrc`
  is ours, so plugin and completion functions are excluded. Names starting with `_` are
  skipped (zoxide's `__zoxide_*`, direnv's `_direnv_hook`).
- **Descriptions** are the only hand-written part, in the `halp.descriptions` option
  (an `attrsOf str` keyed by command name, held in `shared/programs/zsh.nix`). A command with
  no entry is still listed — an alias shows its expansion instead, a function shows a
  blank.
- **Global commands** are the scripts in `scripts/*.sh` whose first ten lines contain
  `# halp: <description>`, read at build time. Opt-in, since not every script there is
  packaged; one named `git-foo.sh` is shown as `git foo`.
- **Project commands** get a "This directory" section: executables in `./` and `./bin/`
  whose first ten lines contain `# halp: <description>`. Opt-in, so unmarked
  executables are not listed. One on PATH (e.g. `bin/` via direnv) shows its bare name,
  otherwise the path to type (`./foo`, `bin/foo`).

## Gotchas
- `nbs` and `nup` end with `exec zsh` so the shell loads the new `.zshrc`. Other open
  tabs keep their old functions and aliases until they run `exec zsh` themselves.
  Dynamic profiles (`darwin/programs/iterm2/DynamicProfiles/`) reload live. The global
  `defaults write com.googlecode.iterm2` keys in `darwin/programs/iterm2.nix` are read at launch
  only, so when they change the activation drops
  `~/.local/state/nixos-config/iterm-restart-needed` and build-switch quits and reopens
  iTerm2. That kills an agent session running inside it mid-switch; run it as
  `env TERM_PROGRAM=other nix run .#build-switch` to print a reminder instead.
- `programs.git.includes` must be used for the `workGitDir` override, not a hand-rolled
  `settings.includeIf`. home-manager emits `includes` with `mkAfter` so they land after
  the global `user.*`; sections in `settings` are sorted alphabetically, which would put
  `includeIf` *before* `user` and let the global identity win.
- `host.nix` is gitignored, and a git flake ref (`.`, `/path/to/repo`) only sees
  tracked files, so it silently ignores `host.nix` and falls back to the `flake.nix`
  defaults. That's why the `build`/`build-switch` apps and `ncheck` use `path:.`
  (which copies the whole directory, `.git` included, ~6 MB). Anything run by hand
  needs the same: `nix eval path:.#…`, `nh darwin switch path:.`. A bare
  `nh darwin switch` (reading `NH_FLAKE`, a plain directory) or
  `darwin-rebuild --flake .` still ignores `host.nix`.
- `specialArg` for the git full name is called `fullName`, not `name`. Don't rename it
  back — home-manager's module system reserves `name` for the user key, and overriding
  it silently breaks `config.home.homeDirectory`.
