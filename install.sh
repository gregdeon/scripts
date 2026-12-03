#!/usr/bin/env bash
# Install this repo's tools and Claude Code settings on a UBC CS machine.
# Safe to re-run. Expects the repo to be cloned at ~/scripts.
#
#   ~/scripts/install.sh            install
#   ~/scripts/install.sh --force    install even if this isn't a *.cs.ubc.ca host
set -euo pipefail
REPO=$(cd "$(dirname "$0")" && pwd -P)
HOME_REAL=$(cd "$HOME" && pwd -P)
PY=/usr/bin/python3   # system Python, not whatever conda puts on PATH

case "$(hostname -f 2>/dev/null)" in
  *.cs.ubc.ca) ;;
  *) [ "${1:-}" = "--force" ] || { echo "Not a UBC CS machine; nothing to do (use --force to install anyway)."; exit 0; } ;;
esac
[ "$REPO" = "$HOME_REAL/scripts" ] ||
  echo "Warning: repo is at $REPO, but the Claude rules and env.sh refer to ~/scripts." >&2

backup() { [ -e "$1" ] && [ ! -L "$1" ] && cp -p "$1" "$1.bak.$(date +%Y%m%d%H%M%S)" && echo "backed up $1"; return 0; }
link() { backup "$2"; ln -sfn "$1" "$2"; echo "linked $2 -> $1"; }

mkdir -p "$HOME/.local/bin" "$HOME/.claude"
for f in "$REPO"/bin/*; do link "$f" "$HOME/.local/bin/$(basename "$f")"; done
link "$REPO/claude/CLAUDE.md" "$HOME/.claude/CLAUDE.md"
link "$REPO/claude/rc-settings.json" "$HOME/.claude/rc-settings.json"

# Claude Code writes to ~/.claude/settings.json itself, so merge rather than link.
"$PY" - "$REPO/claude/settings.json" "$HOME/.claude/settings.json" <<'PY'
import json, os, shutil, sys, time
src, dst = sys.argv[1], sys.argv[2]
new = json.load(open(src))
cur = json.load(open(dst)) if os.path.exists(dst) else {}
before = json.dumps(cur, sort_keys=True)
def merge(a, b):
    for k, v in b.items():
        if isinstance(v, dict) and isinstance(a.get(k), dict):
            merge(a[k], v)
        elif isinstance(v, list) and isinstance(a.get(k), list):
            a[k] = a[k] + [x for x in v if x not in a[k]]
        elif k not in a:
            a[k] = v
merge(cur, new)
if json.dumps(cur, sort_keys=True) == before:
    print("settings.json already has these permissions")
else:
    if os.path.exists(dst):
        shutil.copy2(dst, dst + time.strftime(".bak.%Y%m%d%H%M%S"))
        print("backed up", dst)
    with open(dst, "w") as f:
        json.dump(cur, f, indent=2)
        f.write("\n")
    print("merged permissions into", dst)
PY

# Source env.sh at the top of ~/.bashrc, before Ubuntu's early return for
# non-interactive shells, so ssh commands and Claude's shell get it too.
line='[ -f "$HOME/scripts/env.sh" ] && source "$HOME/scripts/env.sh"'
if ! grep -qF "$line" "$HOME/.bashrc" 2>/dev/null; then
  backup "$HOME/.bashrc"
  { echo "$line"; cat "$HOME/.bashrc" 2>/dev/null || true; } > "$HOME/.bashrc.new" && mv "$HOME/.bashrc.new" "$HOME/.bashrc"
  echo "added env.sh to the top of ~/.bashrc"
fi

echo
echo "Done. Open a new shell, then check: claude-job --help"
echo "Start the Claude server with: ~/scripts/claude/start-server.sh /global/scratch/\$USER/starcraft"
