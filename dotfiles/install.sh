#!/usr/bin/env bash
# Hook this folder's config into a machine. Safe to run more than once.
#
#   ./install.sh
#
# - Adds an [include] for ./gitconfig to ~/.gitconfig
# - Adds `source ./shell.sh` to ~/.bashrc and/or ~/.zshrc
set -euo pipefail

DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"

# --- Git ---
GITCONFIG="$DIR/gitconfig"
if git config --global --get-all include.path 2>/dev/null | grep -qxF "$GITCONFIG"; then
    echo "git:   already includes $GITCONFIG"
else
    git config --global --add include.path "$GITCONFIG"
    echo "git:   added include for $GITCONFIG"
fi

# --- Shell ---
SOURCE_LINE="source \"$DIR/shell.sh\""

add_source_line() {
    local rc="$1"
    if [ -f "$rc" ] && grep -qF "$SOURCE_LINE" "$rc"; then
        echo "shell: $rc already sources shell.sh"
    else
        printf '\n# Shared aliases (from scripts repo)\n%s\n' "$SOURCE_LINE" >> "$rc"
        echo "shell: added to $rc"
    fi
}

found=0
for rc in "$HOME/.bashrc" "$HOME/.zshrc"; do
    if [ -f "$rc" ]; then
        add_source_line "$rc"
        found=1
    fi
done

# Neither file exists yet: create the one for the current shell.
if [ "$found" -eq 0 ]; then
    case "$(basename "${SHELL:-bash}")" in
        zsh) add_source_line "$HOME/.zshrc" ;;
        *)   add_source_line "$HOME/.bashrc" ;;
    esac
fi

echo "Done. Open a new terminal (or source your rc file) to pick up the changes."
