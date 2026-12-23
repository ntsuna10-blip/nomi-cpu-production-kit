#!/usr/bin/env bash
# Windows only (Git Bash + PowerShell 7; Linux/WSL untested). CPU-only local VLM defect sweep over a clip folder (mid + end frame per clip), Qwen3-VL via llama.cpp.
# Add your own continuity question by exporting VLM_PROMPT (keep the JSON keys above, add yours).
# usage: bash vlm_sweep.sh <clips_dir> <out_dir> [threads]
set -uo pipefail
command -v cygpath >/dev/null 2>&1 || { echo "vlm_sweep: tested only on Windows (Git Bash + PowerShell 7); cygpath not found" >&2; exit 2; }
C="$1"; O="$2"; T="${3:-6}"; mkdir -p "$O"; W=$(cd "$(dirname "$0")" && pwd)
FF=${FF:-ffmpeg}; FP=${FP:-ffprobe}
PW=${PW:-pwsh}
P=${VLM_PROMPT:-'You are checking one frame from a film for production defects. Answer ONLY compact JSON with keys: "reference_sheet" (true if the frame is a character turnaround/model sheet: one character in several views side by side on a plain studio background), "text_or_watermark" (true if any readable text, logo or watermark is visible), "scene" (max 12 words).'}
for f in "$C"/*.mp4; do b=$(basename "$f" .mp4); d=$("$FP" -v error -show_entries format=duration -of csv=p=0 "$f")
  for p in 0.5 0.96; do img="$O/${b}_$p.png"; "$FF" -v error -y -ss "$(awk -v d="$d" -v p=$p 'BEGIN{print d*p}')" -i "$f" -frames:v 1 "$img"
    "$PW" -NoProfile -File "$(cygpath -w "$W/vlm_frame.ps1")" -Image "$(cygpath -w "$img")" -Prompt "$P" -Threads "$T" >> "$O/sweep.jsonl"; done; done
python - "$O/sweep.jsonl" <<'PY'
import sys,json,re
rows=[json.loads(l) for l in open(sys.argv[1],encoding='utf-8') if l.strip()]
for r in rows:
    try: a=json.loads(re.sub(r'```(json)?','',r['answer']).strip())
    except Exception: print('UNPARSED',r['image']); continue
    flag=[k for k in ('reference_sheet','text_or_watermark') if a.get(k) is True]
    print(('FLAG ' if flag else 'ok   ')+r['image'].ljust(24),','.join(flag).ljust(30),r['seconds'],'s',a.get('scene',''))
PY
