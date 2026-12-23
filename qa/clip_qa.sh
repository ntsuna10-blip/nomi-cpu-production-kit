#!/usr/bin/env bash
# Per-shot clip QA (read-only, CPU-only). Method inspired by the "check first/middle/last frame" practice of ai-video-replica
# (hiwise/qm-muse-skill, MIT); no code copied.
# usage: bash clip_qa.sh <clips_dir> <out_dir> [shots_tsv: id<TAB>target_frames]
#   per clip: ffprobe spec | ffmpeg scdet in-shot cut (each clip should be ONE shot; a hit = reference leak / jump) |
#   first/mid/last frames strip (judge end state, props, costume continuity by eye)
set -euo pipefail
C="$1"; O="$2"; M="${3:-}"; mkdir -p "$O"
FF=${FF:-ffmpeg}; FP=${FP:-ffprobe}; TH=${SCDET:-12}
echo -e "clip\tw\th\tfps\tframes_target\tseconds\tincut_time\tincut_score" > "$O/qa.tsv"
for f in "$C"/*.mp4; do
  b=$(basename "$f"); id=${b%.mp4}
  spec=$("$FP" -v error -select_streams v:0 -show_entries stream=width,height,r_frame_rate -show_entries format=duration -of default=nw=1:nk=1 "$f" | paste -sd' ')
  read -r w h fps dur <<<"$spec"
  tgt=""; [ -n "$M" ] && tgt=$(awk -F'\t' -v s="$id" '$1==s{print $2}' "$M")
  cut=$("$FF" -hide_banner -nostats -i "$f" -vf "scdet=threshold=$TH:sc_pass=0" -f null - 2>&1 | grep -oE "scd.(time|score): [0-9.]+" | awk '{print $2}' | paste -sd' ' || true)
  read -r sc t <<<"${cut:-- -}"
  echo -e "$id\t$w\t$h\t$fps\t$tgt\t$dur\t$t\t$sc" >> "$O/qa.tsv"
  for p in 0.04 0.5 0.97; do "$FF" -v error -y -ss "$(awk -v d="$dur" -v p=$p 'BEGIN{print d*p}')" -i "$f" -frames:v 1 -vf scale=320:-1 "$O/.${id}_$p.png"; done
  "$FF" -v error -y -i "$O/.${id}_0.04.png" -i "$O/.${id}_0.5.png" -i "$O/.${id}_0.97.png" -filter_complex hstack=3 "$O/${id}_strip.png"
  rm -f "$O"/.${id}_*.png
done
column -t -s$'\t' "$O/qa.tsv"
awk -F'\t' 'NR>1 && $7!="-"{print "IN-SHOT CUT: "$1" at "$7"s score "$8" -> regenerate or trim before it"}' "$O/qa.tsv"
