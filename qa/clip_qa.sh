#!/usr/bin/env bash
# Per-shot clip QA (read-only, CPU-only). Method inspired by the "check first/middle/last frame" practice of ai-video-replica
# (hiwise/qm-muse-skill, MIT); no code copied.
# usage: bash clip_qa.sh <clips_dir> <new_or_empty_out_dir> [shots_tsv: id<TAB>target_frames]
#   per clip: ffprobe spec | ffmpeg scdet in-shot cut (each clip should be ONE shot; a hit = reference leak / jump) |
#   first/mid/last frames strip (judge end state, props, costume continuity by eye)
set -euo pipefail
(( $# >= 2 && $# <= 3 )) || { echo "usage: bash clip_qa.sh <clips_dir> <new_or_empty_out_dir> [shots_tsv]" >&2; exit 2; }
C="$1"; O="$2"; M="${3:-}"
set -- "$C"/*.mp4
[[ $# -gt 0 && -f "$1" ]] || { echo "clip_qa: no .mp4 inputs in $C" >&2; exit 2; }
FF=${FF:-ffmpeg}; FP=${FP:-ffprobe}; TH=${SCDET:-12}
source "$(dirname "$0")/frame_evidence.sh"
mkdir -p -- "$O"
contents=$(ls -A -- "$O")
[[ -z "$contents" ]] || { echo "clip_qa: choose a new or empty output directory (previous or partial evidence preserved)" >&2; exit 2; }
# Claim this output before generating evidence, even if a second invocation saw it empty.
(set -o noclobber; echo -e "clip\tw\th\tfps\tframes_target\tseconds\tincut_time\tincut_score\tfirst_requested_pts\tfirst_actual_pts\tmid_requested_pts\tmid_actual_pts\tlast_requested_pts\tlast_actual_pts" > "$O/qa.tsv") ||
  { echo "clip_qa: output already claimed; choose a new or empty directory" >&2; exit 2; }
frames=$(mktemp -d "$O/.clip-frames.XXXXXX")
trap 'rm -f "$frames/1.png" "$frames/2.png" "$frames/3.png" "$frames/strip.png"; rmdir "$frames"' EXIT
for f in "$@"; do
  b=$(basename "$f"); id=${b%.mp4}
  spec=$("$FP" -v error -select_streams v:0 -show_entries stream=width,height,r_frame_rate -show_entries format=duration -of default=nw=1:nk=1 "$f" | paste -sd' ')
  read -r w h fps dur <<<"$spec"
  tgt=""; [ -n "$M" ] && tgt=$(awk -F'\t' -v s="$id" '$1==s{print $2}' "$M")
  at=$(video_sample_pts "$f" 0 0.5 1)
  read -r at1 at2 at3 <<<"$at"
  # FFmpeg may return success after a decode error unless -xerror is set.
  # A failed scene scan is not "no cut"; preserve the native exit and diagnostics.
  cutlog=$("$FF" -hide_banner -nostats -xerror -copyts -i "$f" -map 0:v:0 -an -vf "scdet=threshold=$TH:sc_pass=0" -f null - 2>&1) ||
    { rc=$?; printf 'clip_qa: scene detection failed for %s\n%s\n' "$f" "$cutlog" >&2; exit "$rc"; }
  cut=$(printf '%s\n' "$cutlog" | awk '
    match($0,/scd[.]score: [0-9.]+/){sc=substr($0,RSTART,RLENGTH);sub(/^.*: /,"",sc)}
    match($0,/scd[.]time: -?[0-9.]+/) && sc!="" && !found{t=substr($0,RSTART,RLENGTH);sub(/^.*: /,"",t);print sc,t;found=1}
    END{if(!found)print "- -"}')
  read -r sc t <<<"$cut"
  pts1=$(video_frame_pts "$f" "$at1" "$frames/1.png" scale=320:-1)
  pts2=$(video_frame_pts "$f" "$at2" "$frames/2.png" scale=320:-1)
  pts3=$(video_frame_pts "$f" "$at3" "$frames/3.png" scale=320:-1)
  "$FF" -v error -n -i "$frames/1.png" -i "$frames/2.png" -i "$frames/3.png" -filter_complex hstack=3 "$frames/strip.png"
  mv -f "$frames/strip.png" "$O/${id}_strip.png"
  rm -f "$frames/1.png" "$frames/2.png" "$frames/3.png"
  echo -e "$id\t$w\t$h\t$fps\t$tgt\t$dur\t$t\t$sc\t$at1\t$pts1\t$at2\t$pts2\t$at3\t$pts3" >> "$O/qa.tsv"
done
if command -v column >/dev/null 2>&1; then
  column -t -s$'\t' "$O/qa.tsv" || cat "$O/qa.tsv"
else
  cat "$O/qa.tsv"
fi
awk -F'\t' 'NR>1 && $7!="-"{print "IN-SHOT CUT: "$1" at "$7"s score "$8" -> regenerate or trim before it"}' "$O/qa.tsv"
