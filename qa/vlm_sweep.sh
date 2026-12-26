#!/usr/bin/env bash
# Windows Git Bash + PowerShell 7, or Linux with native PowerShell 7 and llama.cpp (Linux real inference untested). CPU-only local VLM defect sweep over a clip folder (mid + end frame per clip), Qwen3-VL via llama.cpp.
# Add your own continuity question by exporting VLM_PROMPT (keep the JSON keys above, add yours).
# usage: bash vlm_sweep.sh <clips_dir> <new_or_empty_out_dir> [threads]
set -euo pipefail
shopt -s nullglob
die() { echo "vlm_sweep: $*" >&2; exit 2; }
# cygpath = the tested Windows route. Without it only Linux is accepted, with POSIX paths and native tools.
PY=python
if ! command -v python >/dev/null 2>&1 && command -v python3 >/dev/null 2>&1; then PY=python3; fi
if command -v cygpath >/dev/null 2>&1; then
  route=windows
elif [[ "$(uname -s)" = Linux ]]; then
  route=linux
else
  die "cygpath not found; without it only Linux with native PowerShell 7 is supported"
fi
native_path() {
  local out=$1
  if [[ $route = windows ]]; then out=$(cygpath -w "$1") || return 2; fi
  [[ -n "$out" ]] || return 2
  printf '%s\n' "$out"
}
if (( $# < 2 || $# > 3 )); then echo "usage: bash vlm_sweep.sh <clips_dir> <new_or_empty_out_dir> [threads]" >&2; exit 2; fi
C="$1"; O="$2"; T="${3:-6}"; W=$(cd "$(dirname "$0")" && pwd)
clips=("$C"/*.mp4)
(( ${#clips[@]} )) || { echo "vlm_sweep: no .mp4 inputs in $C" >&2; exit 2; }
FF=${FF:-ffmpeg}; FP=${FP:-ffprobe}
PW=${PW:-pwsh}
# Check the actual native entry points before creating any partial evidence.
for dep in "$FF" "$FP" "$PW" "$PY"; do
  command -v "$dep" >/dev/null 2>&1 || { echo "vlm_sweep: dependency not found: $dep; install/configure it before retrying" >&2; exit 2; }
done
if [[ $route = linux ]]; then
  # Windows executables (WSL interop) would need translated paths and forwarded environment variables; stop instead.
  LC=${LLAMA_MTMD_CLI:-llama-mtmd-cli}
  for dep in "$PW" "$LC"; do
    bin=$(type -P -- "$dep") || die "native executable not found: $dep; install/configure it before retrying"
    real=$(readlink -f -- "$bin") || die "cannot resolve executable: $dep"
    case "${bin,,}|${real,,}" in *.exe\|*|*.exe) die "Windows executable is not supported on Linux/WSL: $dep; use native Linux builds" ;; esac
  done
  [[ -n "${QWEN3VL_DIR:-}" ]] || die "set QWEN3VL_DIR to the folder holding the official Qwen3-VL-4B-Instruct GGUF + mmproj"
  # Same file names as vlm_frame.ps1 with its default -Size 4B.
  for model in Qwen3VL-4B-Instruct-Q4_K_M.gguf mmproj-Qwen3VL-4B-Instruct-Q8_0.gguf; do
    [[ -s "$QWEN3VL_DIR/$model" && -r "$QWEN3VL_DIR/$model" ]] || die "model file missing, empty or unreadable: $QWEN3VL_DIR/$model"
  done
fi
frame_script=$(native_path "$W/vlm_frame.ps1") || die "path translation failed: $W/vlm_frame.ps1"
source "$W/frame_evidence.sh"
mkdir -p "$O"
shopt -s dotglob
contents=("$O"/*)
(( ${#contents[@]} == 0 )) || { echo "vlm_sweep: choose a new or empty output directory (previous evidence preserved)" >&2; exit 2; }
P=${VLM_PROMPT:-'You are checking one frame from a film for production defects. Answer ONLY compact JSON with keys: "reference_sheet" (true if the frame is a character turnaround/model sheet: one character in several views side by side on a plain studio background), "text_or_watermark" (true if any readable text, logo or watermark is visible), "scene" (max 12 words).'}
for f in "${clips[@]}"; do
  b=$(basename "$f" .mp4)
  at=$(video_sample_pts "$f" 0.5 0.96)
  read -r atmid atend <<<"$at"
  for p in 0.5 0.96; do
    img="$O/${b}_$p.png"
    native_img=$(native_path "$img") || die "path translation failed: $img"
    if [[ "$p" = 0.5 ]]; then requested=$atmid; else requested=$atend; fi
    actual=$(video_frame_pts "$f" "$requested" "$img")
    "$PW" -NoProfile -File "$frame_script" -Image "$native_img" -Prompt "$P" -Threads "$T" |
      "$PY" -c 'import sys,json
raw=sys.stdin.read()
try: r=json.loads(raw)
except ValueError: r=None
if isinstance(r,dict):
    r.update(source_clip=sys.argv[1],requested_source_pts=float(sys.argv[2]),actual_source_pts=float(sys.argv[3]))
    print(json.dumps(r))
else: print(json.dumps({"exit":None,"raw":raw,"source_clip":sys.argv[1],"requested_source_pts":float(sys.argv[2]),"actual_source_pts":float(sys.argv[3])}))' "$b" "$requested" "$actual" >> "$O/sweep.jsonl"
  done
done
"$PY" - "$O/sweep.jsonl" "$((2 * ${#clips[@]}))" <<'PY'
import sys,json,re,math
failed=False
with open(sys.argv[1],encoding='utf-8') as f:
    lines=[l for l in f if l.strip()]
if len(lines) != int(sys.argv[2]):
    print(f"INCOMPLETE expected {sys.argv[2]} results, got {len(lines)}", file=sys.stderr)
    failed=True
for line in lines:
    try:
        r=json.loads(line)
        if type(r.get('exit')) is not int or r['exit'] != 0:
            raise ValueError('native VLM exit missing or nonzero')
        if not isinstance(r.get('source_clip'),str) or not r['source_clip'] or any(type(r.get(k)) not in (int,float) or not math.isfinite(r[k]) for k in ('requested_source_pts','actual_source_pts')):
            raise ValueError('source frame identity missing or invalid')
        a=json.loads(re.sub(r'```(json)?','',r['answer']).strip())
        if not isinstance(a,dict) or any(type(a.get(k)) is not bool for k in ('reference_sheet','text_or_watermark')):
            raise ValueError('required defect keys are missing or not boolean')
    except (ValueError,TypeError,KeyError,AttributeError) as e:
        print("UNKNOWN: incomplete or failed VLM result:",str(e),file=sys.stderr)
        failed=True
        continue
    flag=[k for k in ('reference_sheet','text_or_watermark') if a[k]]
    print(('FLAG ' if flag else 'screened (no flags) ')+str(r.get('image','')).ljust(24),','.join(flag).ljust(30),f"source PTS {r.get('actual_source_pts','?')}s (requested {r.get('requested_source_pts','?')}s)",r.get('seconds','?'),'s inference',a.get('scene',''))
sys.exit(2 if failed else 0)
PY
