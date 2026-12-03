# UBC CS and Alliance machines

Notes from probing the machines on 2026-12-02 with `probe_machine.sh` and
`probe_slurm.sh` (both in this folder). Re-run them if things change.

## Summary

| Machine | What it's for | Notes |
|---|---|---|
| `cersei` | Always-on base: Claude Code server, editing, git | i7-4790, 8 threads, 31 GB RAM. TITAN Xp (Pascal, 12 GB, no bf16), shared with labmates and unsupported by current PyTorch wheels: don't use it. |
| `paxos` | Backup base | i7-2600K, 8 threads, 23 GB RAM, no GPU. Usually nobody else logged in. |
| `submit-cs` | Slurm login node for the department cluster | Reachable from lab machines with an SSH key. No MFA. |
| `ubcml` partition | Quick GPU tests | `ubc-ml01`–`07`: about 53 RTX A5000 (Ampere, 24 GB, bf16, sm_86, driver 595), 64-core EPYC, 251 GB RAM per node. Account `rti`. Jobs started immediately on 2026-12-02. |
| `ada_cpu_short` partition | CPU jobs up to 3 h | `ada01`–`21`, 32 cores each, mostly idle. Accepted jobs without an account flag. |
| Vulcan (Alliance) | Real training runs | Account `aip-kevinlb`, 4-GPU jobs. Duo MFA on every new SSH connection. |

Reach lab machines from outside UBC through `jumphost`.

## Slurm access (`submit-cs`)

- Association: account `rti` on partitions `ubcml` and `ubcml-rti`, QOS
  `normal`, no job or time limits set. `ada_cpu_short` also accepts jobs.
- Other partitions with modern GPUs (`anchovy`, `snubfin`, `nlpgpo`,
  `ubcml-hcai`, ...) belong to other groups.
- `ada_gpu` (`ada17`–`21`) has 2015-era Tesla M60s: not worth using.
- Jobs get exactly the CPUs and memory they request; nodes are shared, so
  request what you need.

## Filesystems

| Path | Type | Size / free | Speed | Use for |
|---|---|---|---|---|
| `~` (`/ubc/cs/home/g/gregdeon`) | NFS, shared everywhere | 10 GB quota, ~4 GB free | slow | dotfiles, this repo, small tools only |
| `/global/scratch/$USER` | NFS, shared everywhere | 7.2 PB, 3.1 PB free | ~115 MB/s from desktops (1 Gbit), 300–400 MB/s from GPU nodes; only ~300 creates/s and ~1000 small reads/s | code, environments, data, results |
| `$TMPDIR` in a job | local NVMe, per job | ~200 GB | 500–900 MB/s, ~5000+ small files/s | job inputs/outputs, then copy back |
| `/scratch` on a GPU node | local NVMe, per node, persists | ~6 TB | fast | node-local caches (e.g. unpacked environments) |
| `/tmp`, `/scratch` on desktops | local SATA SSD | 14–30 GB | 100–500 MB/s | small temporary files |

Rules of thumb: avoid thousands of small files on `/global/scratch`; keep data as
a few large files; copy to `$TMPDIR` for repeated reads.

`/global/scratch` may not be backed up; ask the department before relying on it
as the only copy of anything expensive to recreate.

## Software

- Some shells activate a shared Anaconda at `/global/scratch/newmanne/anaconda3NEW`
  (Python 3.6, PyTorch built only up to sm_70). Turn that off with
  `conda config --set auto_activate_base false` and use `uv` instead.
- PyTorch 2.11 wheels from PyPI use CUDA 13, which needs Turing (sm_75) or
  newer: fine on the A5000s and Vulcan, not on Pascal cards like the TITAN Xp.
- `nvidia-smi`, `git`, `tmux`, `node`, `gcc` are installed; `uv` is not by default
  (install it to `~/.local/bin`).

## Vulcan

- Every new SSH connection needs Duo. SSH connection sharing (`ControlMaster`,
  `ControlPersist`) avoids repeated prompts while a connection stays open.
- The Alliance's automation nodes (MFA-free) don't allow LLM agents, and their
  stance on agents using a regular login session is unclear, so Claude doesn't
  SSH to Vulcan; Greg submits Vulcan jobs himself.
