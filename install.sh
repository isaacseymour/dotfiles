#!/usr/bin/env bash
# Sets up Isaac's config on a Linux devbox, and keeps one `claude remote-control` running in
# ~/work, above the repositories, so a session can work across them. For a Mac, use
# bootstrap.sh. Safe to run again.
#
# ./devbox setup runs this, once GitHub and Claude are signed in and the repositories are
# cloned into ~/Developer:
#
#   DEVBOX_DOTFILES=isaacseymour/dotfiles DEVBOX_DOTFILES_SCRIPT=install.sh ./devbox setup
set -euo pipefail

[ "$(uname -s)" = Linux ] || { echo "install.sh is for Linux. On a Mac, use bootstrap.sh." >&2; exit 1; }

HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd -P)
UNITS=$HOME/.config/systemd/user
export PATH="$HOME/.local/bin:$PATH"
# sudo -i sets no session variables, and systemctl --user needs this one.
export XDG_RUNTIME_DIR=${XDG_RUNTIME_DIR:-/run/user/$(id -u)}

step() { printf '\n==> %s\n' "$*"; }

# Links LINK to TARGET, and stops if something else is already there.
link() { # link TARGET LINK
	[ "$(readlink -f "$2")" = "$(readlink -f "$1")" ] && return
	[ ! -e "$2" ] && [ ! -L "$2" ] || { echo "$2 exists and isn't $1" >&2; exit 1; }
	mkdir -p "$(dirname "$2")"
	ln -s "$1" "$2"
}

# The config expects the Mac's layout: ~/work/<repo> and ~/me/dotfiles.
mkdir -p "$HOME/Developer" "$HOME/.local/bin"
link "$HOME/Developer" "$HOME/work"
link "$HERE" "$HOME/me/dotfiles"

if [ ! -d "$HOME/me/dotfiles-private/.git" ]; then
	step "Cloning dotfiles-private"
	git clone git@github.com:isaacseymour/dotfiles-private.git "$HOME/me/dotfiles-private"
fi

if ! command -v chezmoi >/dev/null; then
	step "Installing chezmoi"
	curl -fsSL https://get.chezmoi.io | sh -s -- -b "$HOME/.local/bin"
fi
if ! command -v mise >/dev/null; then
	step "Installing mise"
	curl -fsSL https://mise.run | sh
fi

step "Applying the dotfiles"
# --force: there may be no terminal to ask on, and the repository is the source of truth.
chezmoi init --apply --force --source "$HOME/me/dotfiles"

step "Installing the services"
mkdir -p "$UNITS"
cat >"$UNITS/claude-rc.service" <<'EOF'
[Unit]
Description=Claude Code Remote Control for ~/work
# It exits until its folder is trusted, so never give up on it.
StartLimitIntervalSec=0

[Service]
WorkingDirectory=%h/work
Environment=PATH=%h/.local/bin:%h/.local/share/mise/shims:%h/go/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
# same-dir, because ~/work isn't a git repository, which --spawn worktree needs.
ExecStart=%h/.local/bin/claude remote-control --name devbox --spawn same-dir
Restart=always
RestartSec=30

[Install]
WantedBy=default.target
EOF

cat >"$UNITS/dotfiles-sync.service" <<'EOF'
[Unit]
Description=Pull the dotfiles and apply them

[Service]
Type=oneshot
Environment=PATH=%h/.local/bin:/usr/local/bin:/usr/bin:/bin
# Fast-forward only: local commits or edits that conflict make this fail, not vanish.
ExecStart=/usr/bin/git -C %h/me/dotfiles pull --ff-only -q
ExecStart=/usr/bin/git -C %h/me/dotfiles-private pull --ff-only -q
ExecStart=%h/.local/bin/chezmoi apply --force
EOF

cat >"$UNITS/dotfiles-sync.timer" <<'EOF'
[Unit]
Description=Sync the dotfiles every hour

[Timer]
OnBootSec=5min
OnUnitActiveSec=1h

[Install]
WantedBy=timers.target
EOF

# Remote Control won't start until someone has, at a terminal, trusted the folder and
# answered "Enable Remote Control?" once.
ready() {
	jq -e --arg dir "$(cd "$HOME/work" && pwd -P)" \
		'.remoteDialogSeen == true and .projects[$dir].hasTrustDialogAccepted == true' \
		"$HOME/.claude.json" >/dev/null 2>&1
}
if ! ready && [ -t 0 ] && [ -t 1 ]; then
	step "Accept the prompts for ~/work. Once it says Connected, press Ctrl-C to carry on"
	trap : INT # so Ctrl-C ends Claude, not this script
	(cd "$HOME/work" && claude remote-control --name devbox --spawn same-dir) || true
	trap - INT
fi
ready || echo "Remote Control isn't enabled yet: run 'claude remote-control' in $HOME/work once. The service starts by itself after that."

systemctl --user daemon-reload
systemctl --user enable --now dotfiles-sync.timer claude-rc.service

step "Done. Sessions appear at https://claude.ai/code as devbox."
echo "Status: systemctl --user status claude-rc    Logs: journalctl --user -u claude-rc"
