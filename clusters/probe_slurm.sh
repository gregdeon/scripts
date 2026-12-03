#!/usr/bin/env bash
# Survey a Slurm cluster from its login node: partitions, GPU nodes and how busy
# they are, the queue, your accounts and limits, and how long a small GPU job
# would wait. Submits nothing unless you pass --gpu.
#
#   bash probe_slurm.sh                    survey only
#   bash probe_slurm.sh --gpu PARTITION    also run probe_machine.sh on a GPU node
#                                          (1 GPU, 15 minutes; needs probe_machine.sh
#                                          in the same folder)
#   ACCOUNT=myacct bash probe_slurm.sh ... if jobs need an explicit account
#
# Output is also saved to probe_slurm_<hostname>.txt in the current directory.
set -u
OUT="probe_slurm_$(hostname -s).txt"
exec > >(tee "$OUT") 2>&1
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
ACCT=${ACCOUNT:+--account=$ACCOUNT}
hr() { printf '\n=== %s ===\n' "$1"; }

hr "Login node"
echo "$(hostname -f 2>/dev/null || hostname)  $(date)"
sinfo --version
for d in "$HOME" /global/scratch/"$USER"; do
  df -PhT "$d" 2>/dev/null | awk -v d="$d" 'NR==2 {printf "%-32s %-6s size %-6s free %-6s on %s\n", d, $2, $3, $5, $1}'
done

hr "Partitions (* = default)"
sinfo -o '%16P %6a %12l %6D %10t %G' | sort -u

hr "GPU nodes (GPUs in use now, from Slurm's allocation)"
printf '%-16s %-30s %-5s %-6s %-8s %s\n' NODE GRES USED CPUS MEM_MB STATE
scontrol -o show node 2>/dev/null | awk '/Gres=gpu/ {
  n = g = s = a = c = m = ""
  for (i = 1; i <= NF; i++) {
    k = $i; sub(/=.*/, "", k); v = substr($i, length(k) + 2)
    if (k == "NodeName") n = v; else if (k == "Gres") g = v; else if (k == "State") s = v
    else if (k == "AllocTRES") a = v; else if (k == "CPUTot") c = v; else if (k == "RealMemory") m = v
  }
  u = match(a, /gres\/gpu=[0-9]+/) ? substr(a, RSTART + 9, RLENGTH - 9) : "0"
  printf "%-16s %-30s %-5s %-6s %-8s %s\n", n, g, u, c, m, s
}'
echo "(node features, which often name the GPU model:)"
sinfo -N -h -o '%N %f' 2>/dev/null | awk '$2 != "(null)"' | sort -u | head -40

hr "Queue right now"
echo "all jobs by state:"; squeue -h -o '%T' | sort | uniq -c
echo "jobs asking for GPUs, by partition and state:"
squeue -h -o '%P %T %b' | grep -i gpu | awk '{print $1, $2}' | sort | uniq -c
echo "users with the most jobs:"; squeue -h -o '%u' | sort | uniq -c | sort -rn | head -5

hr "Your accounts and limits"
sacctmgr -nP show assoc user="$USER" format=cluster,account,partition,qos,maxjobs,maxsubmit,maxwall,maxtres,grptres 2>/dev/null |
  sed 's/^/  /' || echo "sacctmgr not available"
echo "QOS limits:"
sacctmgr -nP show qos format=name,priority,maxwall,maxtrespu,maxjobspu,maxsubmitpu 2>/dev/null | sed 's/^/  /' | head -20

hr "When would a 1-GPU, 15-minute test job start? (sbatch --test-only, nothing submitted)"
for p in $(sinfo -h -o '%P %G' | awk '$2 ~ /gpu/ {gsub(/\*/, "", $1); print $1}' | sort -u); do
  printf '%-16s ' "$p"
  sbatch --test-only $ACCT -p "$p" --gres=gpu:1 -t 15 -c 4 --mem=16G --wrap=true 2>&1 | tail -1
done

hr "Your recent jobs (last 30 days): partition, wait before start, run time"
sacct -X -n -S now-30days -o JobID,Partition,Submit,Start,Elapsed,State 2>/dev/null | head -15

if [ "${1:-}" = "--gpu" ]; then
  P=${2:?usage: --gpu PARTITION}
  hr "Running probe_machine.sh on a GPU node in $P (waits for a slot; Ctrl-C to give up)"
  srun $ACCT -p "$P" --gres=gpu:1 -t 15 -c 4 --mem=16G \
    env SIZE_GB=2 bash "$HERE/probe_machine.sh" /global/scratch/"$USER"
fi
echo; echo "Saved to $OUT"
