# Shell environment for UBC CS machines (lab desktops, submit-cs, compute nodes).
# Sourced from ~/.bashrc (install.sh adds the line) and by every claude-job job.
# Does nothing on other machines.
case "$(hostname -f 2>/dev/null)" in
  *.cs.ubc.ca) ;;
  *) return 0 2>/dev/null || exit 0 ;;
esac

case ":$PATH:" in *":$HOME/.local/bin:"*) ;; *) export PATH="$HOME/.local/bin:$PATH" ;; esac

# Home is a 10 GB NFS quota: keep uv's cache and Python installs on /global/scratch.
export UV_CACHE_DIR=/global/scratch/$USER/.cache/uv
export UV_PYTHON_INSTALL_DIR=/global/scratch/$USER/.local/uv-python
# Precompile .pyc files at install time so imports don't write them over NFS.
export UV_COMPILE_BYTECODE=1
