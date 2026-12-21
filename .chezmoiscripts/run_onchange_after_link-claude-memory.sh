#!/bin/sh
# Create symlinks at ~/.claude/projects/<encoded>/memory pointing into the
# dotfiles-private overlay. Discovers projects dynamically by listing
# ~/me/dotfiles-private/claude/memory/*/ — keeps repo names out of the public
# source tree.
#
# Encoded path follows Claude Code's convention (every character of the real path
# that isn't a letter or digit becomes `-`); we assume each memory dir <X>
# corresponds to ~/work/<X>. ~/work is a symlink on the devbox, so resolve it.
# Repos elsewhere need their symlink set up by hand.
set -e

PRIVATE="$HOME/me/dotfiles-private/claude/memory"
[ -d "$PRIVATE" ] || exit 0

work=$(cd "$HOME/work" 2>/dev/null && pwd -P) || work="$HOME/work"

for memory_dir in "$PRIVATE"/*/; do
  proj=$(basename "$memory_dir")
  encoded=$(printf '%s' "$work/$proj" | sed 's/[^a-zA-Z0-9]/-/g')
  target="$HOME/.claude/projects/$encoded/memory"
  mkdir -p "$(dirname "$target")"
  # Already a symlink — trust it
  [ -L "$target" ] && continue
  # Real dir/file at target — back up and replace with symlink
  [ -e "$target" ] && mv "$target" "$target.backup-$(date +%s)"
  ln -s "${memory_dir%/}" "$target"
  echo "→ Linked ~/.claude/projects/$encoded/memory → $proj"
done
