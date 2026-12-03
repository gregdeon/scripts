# Working on UBC CS machines

You are usually running on `cersei` (a shared lab desktop: 8 old CPU cores, no
GPU you should use) for Greg. Other people use these machines and the cluster.
Details about every machine are in `~/scripts/clusters/README.md`.

## Where things live
- Home (`~`) is NFS with a 10 GB quota and little free space. Never put
  environments, caches, data or outputs there.
- Work under `/global/scratch/$USER/`. It is NFS shared by every lab machine and
  compute node: big sequential reads and writes are fine (100-400 MB/s), but each
  file open/create is slow (~300-1000 per second). Avoid creating thousands of
  small files there; prefer a few large files (Parquet shards, tarballs).
- Inside a job, `$TMPDIR` is a fast local NVMe disk (~200 GB) that is deleted when
  the job ends. Copy inputs there, write many-small-file outputs there, and copy
  results back to `/global/scratch` at the end.

## Running things
- When building a project environment on `cs.ubc.ca` machines, build it as a
  CPU job: `claude-job cpu --time 60 --cpus 8 --mem 16 --name uv-sync -- uv sync --compile-bytecode`.
- Run GPU or CPU-heavy work only through `claude-job` (see `claude-job --help`):
  `claude-job gpu --time 15 --name smoke -- uv run python -m pytest tests/`.
  It caps time, CPUs, memory and concurrent jobs, and logs every submission.
  Do not use `sbatch`, `srun` or `salloc` directly, and don't run heavy work on
  `cersei` itself (quick checks under a minute are fine).
- After submitting, wait with `claude-job wait JOBID`, run in the background
  (or with Monitor) so you're woken when it ends; don't `sleep` in the
  foreground or write your own polling loops (they need approval). It checks
  once a minute, gives up after 200 minutes by default (`claude-job wait JOBID
  MINUTES` to change that), and prints the job's final state and the end of
  its log. Exit status: 0 completed, 1 failed, 2 still running at the limit.
  `claude-job status` and `claude-job log JOBID` are for quick checks.
- If a job fails, read the log, fix the cause, and resubmit. Don't resubmit the
  same failing job unchanged, and stop after a few attempts to report back.
- Python: use `uv` (`uv run ...`). Never use the shared Anaconda under
  `/global/scratch/newmanne/` that some shells put on PATH; it is Python 3.6 with
  a PyTorch build that cannot use these GPUs.

## Vulcan (Alliance cluster)
- Real training runs happen on Vulcan, but Greg submits those himself. Don't SSH
  to Vulcan. Prepare the job script and data, then tell Greg the exact command.

## Git and reporting
- Work on a branch; commit in small steps with clear messages. Never push to
  `main`/`master` or force-push.
- When you finish or get stuck, summarise what you ran (job IDs), what happened
  and what you changed, so Greg can check it from his phone.
- Don't edit `~/scripts`, `~/.claude` or shell startup files. They hold these
  rules; Greg changes them himself.
