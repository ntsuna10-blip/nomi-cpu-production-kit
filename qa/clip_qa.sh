#!/usr/bin/env bash
# Per-shot clip QA (read-only, CPU-only). Method inspired by the "check first/middle/last frame" practice of ai-video-replica
# (hiwise/qm-muse-skill, MIT); no code copied.
# usage: bash clip_qa.sh <clips_dir> <new_or_empty_out_dir> [shots_tsv: id<TAB>target_frames] [frame_refs_tsv: clip_id<TAB>original<TAB>original_start<TAB>clip_start<TAB>duration]
#   per clip: ffprobe spec | ffmpeg scdet scene change (a hit needs review: it may be a leak, jump, intended cut or fast motion) |
#   first/mid/last frames strip (judge end state, props, costume continuity by eye)
#   frame_refs_tsv (optional): compare decoded-frame SHA-256 of unmodified regions against their original clips;
#   differing decoded dimensions/SAR, hashes or final-frame duration fail with exit 2 even if PTS and full decode are clean;
#   an unknown final-frame duration also exits 2, reported as not verified rather than as a mismatch.
set -euo pipefail
(( $# >= 2 && $# <= 4 )) || { echo "usage: bash clip_qa.sh <clips_dir> <new_or_empty_out_dir> [shots_tsv] [frame_refs_tsv]" >&2; exit 2; }
C="$1"; O="$2"; M="${3:-}"; R="${4:-}"
set -- "$C"/*.mp4
[[ $# -gt 0 && -f "$1" ]] || { echo "clip_qa: no .mp4 inputs in $C" >&2; exit 2; }
FF=${FF:-ffmpeg}; FP=${FP:-ffprobe}; TH=${SCDET:-12}
source "$(dirname "$0")/frame_evidence.sh"
if [ -n "$R" ]; then
  [ -f "$R" ] || { echo "clip_qa: frame_refs_tsv not found: $R" >&2; exit 2; }
  while IFS=$'\t' read -r rid rorig ros rcs rdur || [ -n "${rid:-}" ]; do
    rid=${rid%$'\r'}; rdur=${rdur%$'\r'}
    case "$rid" in ''|'#'*) continue;; esac
    [[ -n "$rorig" && "$ros" =~ ^[0-9]+([.][0-9]+)?$ && "$rcs" =~ ^[0-9]+([.][0-9]+)?$ && "$rdur" =~ ^[0-9]+([.][0-9]+)?$ ]] ||
      { echo "clip_qa: frame_refs_tsv row needs 5 tab-separated fields with numeric starts/duration: $rid" >&2; exit 2; }
    awk -v d="$rdur" 'BEGIN{exit !(d+0>0)}' || { echo "clip_qa: frame_refs_tsv duration must be > 0: $rid" >&2; exit 2; }
    [ -f "$rorig" ] || { echo "clip_qa: frame_refs_tsv original not found: $rorig" >&2; exit 2; }
    known=0; for rf in "$@"; do rb=$(basename "$rf"); [ "${rb%.mp4}" = "$rid" ] && known=1; done
    [ "$known" -eq 1 ] || { echo "clip_qa: frame_refs_tsv unknown clip id: $rid" >&2; exit 2; }
  done < "$R"
fi
mkdir -p -- "$O"
contents=$(ls -A -- "$O")
[[ -z "$contents" ]] || { echo "clip_qa: choose a new or empty output directory (previous or partial evidence preserved)" >&2; exit 2; }
# Claim this output before generating evidence, even if a second invocation saw it empty.
(set -o noclobber; echo -e "clip\tw\th\tfps\tframes_target\tseconds\tincut_time\tincut_score\tfirst_requested_pts\tfirst_actual_pts\tmid_requested_pts\tmid_actual_pts\tlast_requested_pts\tlast_actual_pts" > "$O/qa.tsv") ||
  { echo "clip_qa: output already claimed; choose a new or empty directory" >&2; exit 2; }
if [ -n "$R" ]; then
  (set -o noclobber; printf 'clip\toriginal\toriginal_start\tclip_start\tduration\toriginal_frames\tclip_frames\tresult\toriginal_mismatch_pts\tclip_mismatch_pts\toriginal_hash\tclip_hash\toriginal_final_duration\tclip_final_duration\n' > "$O/frame_hash.tsv") ||
    { echo "clip_qa: output already claimed; choose a new or empty directory" >&2; exit 2; }
fi
frames=$(mktemp -d "$O/.clip-frames.XXXXXX")
trap 'rm -f "$frames/1.png" "$frames/2.png" "$frames/3.png" "$frames/strip.png" "$frames/ref.hash" "$frames/clip.hash"; rmdir "$frames"' EXIT
hash_bad=0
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
  if [ -n "$R" ]; then
    rows=$(awk -F'\t' -v s="$id" '!/^#/ && NF && $1==s{print $2 "\t" $3 "\t" $4 "\t" $5}' "$R")
    while IFS=$'\t' read -r rorig ros rcs rdur; do
      [ -n "$rorig" ] || continue
      rdur=${rdur%$'\r'}
      oh=$(video_frame_hashes "$rorig" "$ros" "$rdur" geometry) ||
        { rc=$?; printf 'clip_qa: frame hash extraction failed for %s from %s\n' "$id" "$rorig" >&2; exit "$rc"; }
      ch=$(video_frame_hashes "$f" "$rcs" "$rdur" geometry) ||
        { rc=$?; printf 'clip_qa: frame hash extraction failed for %s (%s)\n' "$id" "$f" >&2; exit "$rc"; }
      printf '%s\n' "$oh" > "$frames/ref.hash"
      printf '%s\n' "$ch" > "$frames/clip.hash"
      summary=$(awk -F'\t' '
        FNR==NR{n++;rp[n]=$1;rh[n]=$2;rg[n]=$3;next}
        {m++;cp[m]=$1;chh[m]=$2;cg[m]=$3}
        END{
          bad=(n!=m);bp="-";bc="-";oh="-";ch="-";og="-";ng="-"
          for(i=1;i<=(n<m?n:m);i++){
            if(rp[i]!=cp[i]||rh[i]!=chh[i]||rg[i]!=cg[i]){
              bad=1;bp=rp[i];bc=cp[i];oh=rh[i];ch=chh[i];og=rg[i];ng=cg[i];break
            }
          }
          printf "%d\t%d\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n",n,m,(bad?"FAIL":"PASS"),bp,bc,oh,ch,og,ng
        }' "$frames/ref.hash" "$frames/clip.hash")
      IFS=$'\t' read -r no nc result ompts cmpts ohash chash ogeom cgeom <<<"$summary"
      if [ "$ogeom" != "$cgeom" ]; then
        printf 'FRAME GEOMETRY MISMATCH: %s original=%s clip=%s\n' "$id" "$ogeom" "$cgeom" >&2
      fi
      # PTS spacing fixes every earlier frame duration; only the final one needs its own check.
      ofd=-; cfd=-
      if [ "$result" = PASS ]; then
        last=$(tail -n 1 "$frames/ref.hash" | cut -f1)
        ofd=$(video_final_duration "$rorig" "$ros" "$rdur" "$last") ||
          { rc=$?; printf 'clip_qa: final frame duration probe failed for %s from %s\n' "$id" "$rorig" >&2; exit "$rc"; }
        cfd=$(video_final_duration "$f" "$rcs" "$rdur" "$last") ||
          { rc=$?; printf 'clip_qa: final frame duration probe failed for %s (%s)\n' "$id" "$f" >&2; exit "$rc"; }
        # 3 us covers ffprobe's microsecond rounding.
        if [ "$ofd" = unknown ] || [ "$cfd" = unknown ]; then result=UNKNOWN_DURATION
        elif ! awk -v a="$ofd" -v b="$cfd" 'BEGIN{d=a-b;exit !(d<=0.000003&&d>=-0.000003)}'; then result=FAIL_DURATION; fi
      fi
      printf '%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n' "$id" "$rorig" "$ros" "$rcs" "$rdur" "$no" "$nc" "$result" "$ompts" "$cmpts" "$ohash" "$chash" "$ofd" "$cfd" >> "$O/frame_hash.tsv"
      [ "$result" = PASS ] || hash_bad=1
    done <<< "$rows"
  fi
done
if command -v column >/dev/null 2>&1; then
  column -t -s$'\t' "$O/qa.tsv" || cat "$O/qa.tsv"
else
  cat "$O/qa.tsv"
fi
awk -F'\t' 'NR>1 && $7!="-"{print "REVIEW SCENE CHANGE: "$1" at "$7"s score "$8}' "$O/qa.tsv"
if [ -n "$R" ]; then
  awk -F'\t' 'NR>1 && $8=="FAIL"{print "FRAME HASH MISMATCH: "$1" original="$2" original_start="$3" clip_start="$4" duration="$5" frames="$6"/"$7" original_offset_pts="$9" clip_offset_pts="$10" original_hash="$11" clip_hash="$12}
    NR>1 && $8=="FAIL_DURATION"{print "FINAL FRAME DURATION MISMATCH: "$1" original="$2" original_start="$3" clip_start="$4" original_seconds="$13" clip_seconds="$14}
    NR>1 && $8=="UNKNOWN_DURATION"{print "FINAL FRAME DURATION NOT VERIFIED: "$1" original="$2" original_start="$3" clip_start="$4" original_seconds="$13" clip_seconds="$14}' "$O/frame_hash.tsv"
  [ "$hash_bad" -eq 0 ] || exit 2
fi
