#!/usr/bin/env bash
# Sets up Isaac's config on a Linux devbox, and keeps `claude remote-control` running for each repository in ~/work. For a Mac, use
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
cat >"$UNITS/claude-rc@.service" <<'EOF'
[Unit]
Description=Claude Code Remote Control for ~/work/%i
# It exits until its folder is trusted, so never give up on it.
StartLimitIntervalSec=0

[Service]
WorkingDirectory=%h/work/%i
Environment=PATH=%h/.local/bin:%h/.local/share/mise/shims:%h/go/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin
ExecStart=%h/.local/bin/claude remote-control --name devbox-%i --spawn worktree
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

repos=()
for dir in "$HOME"/work/*/; do
	[ -d "$dir/.git" ] && repos+=("$(basename "$dir")")
done

# Claude Code won't serve a folder until someone has accepted its trust prompt there.
trusted() { # trusted REPO
	jq -e --arg dir "$(cd "$HOME/work/$1" && pwd -P)" \
		'.projects[$dir].hasTrustDialogAccepted == true' "$HOME/.claude.json" >/dev/null 2>&1
}
for repo in ${repos[@]+"${repos[@]}"}; do
	trusted "$repo" && continue
	if [ -t 0 ] && [ -t 1 ]; then
		step "Trust ~/work/$repo: accept the prompt, then type /exit"
		(cd "$HOME/work/$repo" && claude) || true
	fi
	trusted "$repo" ||
		echo "$HOME/work/$repo isn't trusted yet: run 'claude' there once. Its service starts by itself after that."
done

systemctl --user daemon-reload
systemctl --user enable --now dotfiles-sync.timer
for repo in ${repos[@]+"${repos[@]}"}; do
	systemctl --user enable --now "claude-rc@$repo.service"
done

step "Done. Sessions appear at https://claude.ai/code as devbox-<repo>."
echo "Status: systemctl --user status 'claude-rc@*'    Logs: journalctl --user -u claude-rc@<repo>"
