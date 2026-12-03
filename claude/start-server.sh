#!/usr/bin/env bash
# Start the always-on Claude Code Remote Control server in a tmux session named
# "claude", restarting it if it exits (it gives up after ~10 min without network).
#
#   start-server.sh [DIR]          default DIR: /global/scratch/$USER/starcraft
#   SPAWN=worktree start-server.sh  one git worktree per session (default same-dir)
#
# Safe to run again: it does nothing if the session already exists. For a
# restart after reboots, add to `crontab -e` (if the department allows it):
#   @reboot $HOME/scripts/claude/start-server.sh
# The first time in a directory, attach (tmux attach -t claude) to answer the
# trust and spawn-mode questions.
set -u
SESSION=claude
if [ "${1:-}" = "--loop" ]; then
  shift; dir=$1
  source "$HOME/scripts/env.sh"
  cd "$dir" || exit 1
  while true; do
    "$HOME/.local/bin/claude" remote-control --spawn "${SPAWN:-same-dir}" \
      --settings "$HOME/.claude/rc-settings.json"
    echo "claude remote-control exited ($?); restarting in 30 s (Ctrl-C to stop)"
    sleep 30
  done
fi

dir=${1:-/global/scratch/$USER/starcraft}
[ -d "$dir" ] || { echo "no such directory: $dir" >&2; exit 1; }
if tmux has-session -t "$SESSION" 2>/dev/null; then
  echo "tmux session '$SESSION' already running; attach with: tmux attach -t $SESSION"
  exit 0
fi
tmux new-session -d -s "$SESSION" -c "$dir" \
  "SPAWN=${SPAWN:-same-dir} bash $(printf '%q' "$0") --loop $(printf '%q' "$dir")"
echo "Started. Attach with: tmux attach -t $SESSION   (detach: Ctrl-b d)"
