#!/bin/bash
# SessionStart hook. The desktop app creates session worktrees without
# applying worktree.symlinkDirectories, so each session ran `yarn install`
# and kept its own ~6 GB node_modules. This links the listed folders to the
# main checkout, as Claude Code already does for subagent worktrees.
# It never touches a folder that already exists.

top=$(git rev-parse --show-toplevel 2>/dev/null) || exit 0
common=$(git rev-parse --path-format=absolute --git-common-dir 2>/dev/null) || exit 0
main=$(dirname "$common")
[ "$top" = "$main" ] && exit 0 # not a linked worktree

for rel in node_modules apps/dashboard/node_modules .yarn/cache; do
  src="$main/$rel"
  dst="$top/$rel"
  [ -d "$src" ] || continue
  [ -e "$dst" ] || [ -L "$dst" ] && continue
  mkdir -p "$(dirname "$dst")"
  ln -s "$src" "$dst"
done
exit 0
