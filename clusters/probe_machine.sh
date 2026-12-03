#!/usr/bin/env bash
# Size up a machine before using it as an always-on base for Claude Code:
# CPU, memory, who else is using it, GPUs, tools, network, and disk speed.
# Only writes temporary test files, which it removes. Takes a few minutes.
#
#   bash probe_machine.sh [dir ...]            e.g. /global/scratch/$USER
#   SIZE_GB=8 bash probe_machine.sh ...        sequential test size (default 4)
#
# Output is also saved to probe_<hostname>.txt in the current directory.
set -u
SIZE_GB=${SIZE_GB:-4}
SMALL_FILES=${SMALL_FILES:-3000}
OUT="probe_$(hostname -s).txt"
exec > >(tee "$OUT") 2>&1

hr() { printf '\n=== %s ===\n' "$1"; }
have() { command -v "$1" >/dev/null 2>&1; }
TMPDIRS=()
cleanup() { for t in "${TMPDIRS[@]}"; do rm -rf "$t"; done; }
trap cleanup EXIT INT TERM

hr "Host"
echo "$(hostname -f 2>/dev/null || hostname)  $(date)"
[ -r /etc/os-release ] && . /etc/os-release && echo "$PRETTY_NAME, kernel $(uname -r)"
echo "glibc: $(ldd --version 2>/dev/null | head -1)"
uptime

hr "CPU and memory"
echo "cores: $(nproc)"
lscpu 2>/dev/null | grep -E '^(Model name|Socket\(s\)|Core\(s\) per socket|Thread\(s\) per core)'
free -h
echo "users logged in: $(who | awk '{print $1}' | sort -u | tr '\n' ' ')"
echo "busiest processes:"
ps -eo user:12,pcpu,pmem,etime,comm --sort=-pcpu | head -8

hr "GPUs"
if have nvidia-smi; then
  nvidia-smi --query-gpu=index,name,memory.total,memory.used,utilization.gpu,compute_cap,driver_version --format=csv
  echo "processes on GPUs (pid, user, memory):"
  nvidia-smi --query-compute-apps=pid,used_memory,process_name --format=csv,noheader 2>/dev/null |
    while IFS=, read -r pid mem name; do
      printf '  %-8s %-12s %s %s\n' "$pid" "$(ps -o user= -p "$pid" 2>/dev/null)" "$mem" "$name"
    done
else
  echo "nvidia-smi not found"
fi

hr "Tools"
for t in git tmux screen uv python3 conda module curl rsync fio node gcc; do
  printf '%-8s %s\n' "$t" "$(command -v "$t" 2>/dev/null || echo '-')"
done
python3 --version 2>&1
[ -e /etc/slurm/slurm.conf ] || have sinfo && { echo "Slurm:"; sinfo -s 2>/dev/null | head; }

hr "Network"
for url in https://api.anthropic.com https://claude.ai https://pypi.org https://github.com; do
  printf '%-28s %s\n' "$url" "$(curl -s -o /dev/null -m 10 -w 'HTTP %{http_code} in %{time_total}s' "$url" 2>&1)"
done
if timeout 5 bash -c '</dev/tcp/vulcan.alliancecan.ca/22' 2>/dev/null; then
  echo "vulcan.alliancecan.ca:22 reachable"
else
  echo "vulcan.alliancecan.ca:22 NOT reachable"
fi
echo "download speed (100 MB): $(curl -s -o /dev/null -m 60 -w '%{speed_download}' \
  'https://speed.cloudflare.com/__down?bytes=100000000' | awk '{if ($1 > 0) printf "%.0f MB/s", $1/1e6; else print "failed"}')"

hr "Filesystems"
DIRS=("$HOME" "${TMPDIR:-/tmp}")
for d in /local /scratch /localscratch /data /tmp; do
  [ -d "$d" ] && [ -w "$d" ] && [[ ! " ${DIRS[*]} " == *" $d "* ]] && DIRS+=("$d")
done
DIRS+=("$@")
for d in "${DIRS[@]}"; do
  df -PhT "$d" 2>/dev/null | awk -v d="$d" 'NR==2 {printf "%-32s %-7s size %-6s free %-6s on %s\n", d, $2, $3, $5, $1}'
done
have quota && { echo "quota:"; quota -s 2>/dev/null | sed 's/^/  /' | head -15; }
echo "local block devices (ROTA=1 means spinning disk):"
lsblk -d -o NAME,ROTA,SIZE,MODEL 2>/dev/null | sed 's/^/  /'

hr "Disk speed: ${SIZE_GB} GB sequential write/read, ${SMALL_FILES} x 16 KB small files"
echo "(if a read is much faster than its write, it was probably served from cache)"
for d in "${DIRS[@]}"; do
  if [ ! -w "$d" ]; then echo "$d: not writable, skipped"; continue; fi
  avail_kb=$(df -Pk "$d" | awk 'NR==2{print $4}')
  need_kb=$(awk -v g="$SIZE_GB" 'BEGIN{printf "%d", g * 2 * 1024 * 1024}')
  if [ "$avail_kb" -lt "$need_kb" ]; then
    echo "$d: not enough free space for the test, skipped"; continue
  fi
  t=$(mktemp -d "$d/.probe_XXXXXX") || continue
  TMPDIRS+=("$t")
  python3 - "$t" "$SIZE_GB" "$SMALL_FILES" "$d" <<'PY'
import os, sys, time
t, size_gb, n_small, label = sys.argv[1], float(sys.argv[2]), int(sys.argv[3]), sys.argv[4]
evict = lambda fd: hasattr(os, "posix_fadvise") and os.posix_fadvise(fd, 0, 0, os.POSIX_FADV_DONTNEED)
chunk = os.urandom(64 << 20)            # incompressible, so compressing filesystems can't cheat
total = int(size_gb * (1 << 30)); big = os.path.join(t, "big")
t0 = time.time()
with open(big, "wb", buffering=0) as f:
    left = total
    while left > 0:
        left -= f.write(chunk[: min(len(chunk), left)])
    os.fsync(f.fileno()); evict(f.fileno())
w = total / (time.time() - t0) / 1e6
t0 = time.time()
with open(big, "rb", buffering=0) as f:
    while f.read(16 << 20):
        pass
r = total / (time.time() - t0) / 1e6
os.remove(big)
small = os.path.join(t, "small"); os.mkdir(small); payload = chunk[: 16 << 10]
t0 = time.time()
for i in range(n_small):
    with open(os.path.join(small, f"{i}.bin"), "wb") as f:
        f.write(payload)
os.sync(); cw = n_small / (time.time() - t0)
for name in os.listdir(small):
    fd = os.open(os.path.join(small, name), os.O_RDONLY); evict(fd); os.close(fd)
t0 = time.time()
for name in os.listdir(small):
    with open(os.path.join(small, name), "rb") as f:
        f.read()
cr = n_small / (time.time() - t0)
print(f"{label:32s} write {w:7.0f} MB/s  read {r:7.0f} MB/s  small files: create {cw:6.0f}/s  read {cr:6.0f}/s")
PY
done

hr "GPU compute (only if PyTorch is importable)"
python3 - <<'PY' 2>&1
import time
try:
    import torch
except ImportError:
    print("skipped: python3 has no PyTorch (run again inside a venv that has it)"); raise SystemExit
if not torch.cuda.is_available():
    print("PyTorch found, but CUDA not available"); raise SystemExit
for i in range(torch.cuda.device_count()):
    free, tot = torch.cuda.mem_get_info(i)
    p = torch.cuda.get_device_properties(i)
    print(f"GPU {i}: {p.name}, {free/2**30:.1f}/{tot/2**30:.1f} GiB free, bf16 {'yes' if torch.cuda.is_bf16_supported() else 'no'}")
dev = "cuda:0"
for dt in (torch.float32, torch.float16):
    a = torch.randn(4096, 4096, device=dev, dtype=dt); b = torch.randn_like(a)
    for _ in range(3): a @ b
    torch.cuda.synchronize(); t0 = time.time(); n = 20
    for _ in range(n): a @ b
    torch.cuda.synchronize()
    print(f"GPU 0 {str(dt):14s} matmul: {2 * 4096**3 * n / (time.time() - t0) / 1e12:.1f} TFLOPS")
PY

echo; echo "Saved to $OUT"
