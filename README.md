# scripts

Greg's utility scripts, plus the setup that lets Claude Code work semi-autonomously
on UBC CS machines.

```
bin/          tools linked onto PATH on UBC machines (claude-job, ...)
clusters/     notes about the machines, and the probe scripts that produced them
claude/       Claude Code instructions and settings
env.sh        shell environment for UBC machines (uv locations, PATH)
install.sh    links/merges everything into place on a UBC machine
```

## Setup on a UBC machine (once; home is shared, so it covers every lab machine)

```bash
git clone git@github.com:<you>/scripts.git ~/scripts
~/scripts/install.sh
exec bash
claude-job --help
~/scripts/claude/start-server.sh /global/scratch/$USER/starcraft
```

`install.sh` links `bin/*` into `~/.local/bin`, links `claude/CLAUDE.md` and
`claude/rc-settings.json` into `~/.claude/`, merges `claude/settings.json` into
`~/.claude/settings.json` (Claude Code writes that file too, so it isn't linked),
and sources `env.sh` from the top of `~/.bashrc`. It backs up anything it
replaces. After `git pull`, re-run it to pick up new permission rules.

## How Claude is set up

- **Where it runs:** `claude remote-control` in tmux on `cersei`
  (`claude/start-server.sh`), reachable from claude.ai/code and the Claude app.
- **Mode:** `rc-settings.json` turns auto mode off and starts sessions in
  `acceptEdits`: file edits inside the working folder go through without asking
  (they're reversible and show up in git diffs), but commands not explicitly
  allowed need approval (sent as a push notification if enabled with `/config`).
- **Allowed without asking** (`claude/settings.json`): `claude-job`, Slurm status
  commands (`squeue`, `sacct`, `sinfo`; from lab machines use `claude-job status`), `nvidia-smi`,
  `sleep`, read-only git commands, `git add`/`commit`/`fetch`/`pull`, creating
  and switching branches, and `uv sync`.
- **Denied outright:** SSH to Vulcan, force-pushes and pushes to main/master,
  `git switch --force`, and
  edits to `~/scripts`, `~/.claude`, `~/.bashrc` and `~/.ssh` (so Claude can't
  change its own rules).
- **Instructions:** `claude/CLAUDE.md`, loaded in every session on UBC machines.

Bash permission rules match command prefixes; they are guardrails, not a
sandbox. The real protection is that everything else asks first.

Allowing `claude-job` means Claude can run code it wrote on a compute node
without asking. That code runs as you and can read and write your files on
`/global/scratch`. The caps limit how long and how big it is, not what it does.

## claude-job

Submits capped jobs through `submit-cs` from any lab machine, from the current
directory (which must be on `/global/scratch` or in your home):

```bash
claude-job gpu --time 15 --name smoke -- uv run python -m pytest training/
claude-job cpu --time 60 --cpus 8 -- uv run python some_script.py
claude-job status [JOBID]
claude-job log JOBID
claude-job wait JOBID        # until it ends, checking once a minute; meant for the background
claude-job cancel JOBID
```

| | GPU (`ubcml`, 1 × A5000) | CPU (`ada_cpu_short`) |
|---|---|---|
| Time | 15 min default, 30 max | 30 min default, 180 max |
| CPUs | 4 default, 8 max | 4 default, 16 max |
| Memory | 32 GB default, 64 max | 16 GB default, 64 max |

At most 2 `claude-*` jobs queued or running at once. Output goes to
`logs/claude/<name>-<jobid>.out`, and each submission is recorded in
`logs/claude/jobs.tsv` (the folder ignores itself in git). For repos with a
`pyproject.toml`, jobs use the Python environment at
`/global/scratch/$USER/venvs/<repo>`, shared by all worktrees of that repo. A
repo can add `.claude/job-setup.sh` to run project-specific setup at the start
of each job. Change the caps at the top of `bin/claude-job`.
