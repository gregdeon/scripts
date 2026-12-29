# Shared shell setup, sourced from ~/.bashrc or ~/.zshrc.
# Works in both bash and zsh.

# g = git  (subcommand shortcuts like `g s` live in ./gitconfig)
alias g=git

# Make tab completion work for `g` the same as for `git`.
if [ -n "$ZSH_VERSION" ]; then
    # zsh: needs compinit to have run already (Oh My Zsh and most setups do this).
    if (( $+functions[compdef] )); then
        compdef g=git
    fi
elif [ -n "$BASH_VERSION" ]; then
    # bash: git's completion is often lazy-loaded; load it if needed.
    if ! type __git_complete >/dev/null 2>&1 && type _completion_loader >/dev/null 2>&1; then
        _completion_loader git >/dev/null 2>&1
    fi
    if type __git_complete >/dev/null 2>&1; then
        __git_complete g __git_main
    fi
fi

va() {
  local dir="$PWD"
  while [[ -n "$dir" && ! -f "$dir/.venv/bin/activate" ]]; do
    dir="${dir%/*}"
  done
  if [[ -n "$dir" ]]; then
    source "$dir/.venv/bin/activate"
  else
    echo "No .venv found" >&2
    return 1
  fi
}
