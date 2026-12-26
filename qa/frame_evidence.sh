# Shared source-PTS sampling for the two frame checks. Packet timestamps avoid
# decoding twice; showinfo confirms the actual decoded frame on extraction.
video_sample_pts() {
  local src=$1 packets; shift
  packets=$("$FP" -v error -select_streams v:0 -show_entries packet=pts_time,flags -of csv=p=0 "$src") || return $?
  printf '%s\n' "$packets" | awk -F, -v fractions="$*" '
    $1=="N/A" && $2 !~ /D/ {missing=1}
    $1 ~ /^-?[0-9]+([.][0-9]+)?$/ && $2 !~ /D/ {v[++n]=$1+0;if(n==1||v[n]<lo)lo=v[n];if(n==1||v[n]>hi)hi=v[n]}
    END{if(!n||missing){print "No complete usable video packet PTS" > "/dev/stderr";exit 2};k=split(fractions,p," ");for(j=1;j<=k;j++){target=lo+(hi-lo)*p[j];best=v[1];for(i=2;i<=n;i++)if((v[i]-target)^2<(best-target)^2)best=v[i];printf "%s%.6f",(j==1?"":" "),best};print ""}'
}
video_frame_pts() {
  local src=$1 at=$2 dest=$3 extra=${4:-} seek log actual rc
  seek=$(awk -v t="$at" 'BEGIN{printf "%.6f",t-0.000001}')
  log=$("$FF" -hide_banner -loglevel info -xerror -copyts -seek_timestamp 1 -ss "$seek" -i "$src" -map 0:v:0 -an -frames:v 1 -vf "showinfo=checksum=0${extra:+,$extra}" -n "$dest" 2>&1) ||
    { rc=$?; printf '%s\n' "$log" >&2; return "$rc"; }
  actual=$(printf '%s\n' "$log" | awk '/config in time_base:/{split($0,a,"time_base: ");split(a[2],b,",");split(b[1],tb,"/")} match($0,/ pts: *-?[0-9]+/) && tb[2]+0>0{v=substr($0,RSTART,RLENGTH);sub(/^ pts: */,"",v);printf "%.6f\n",v*tb[1]/tb[2];exit}')
  [[ -s "$dest" && -n "$actual" ]] || { printf 'No verified frame from %s at requested source PTS %s\n%s\n' "$src" "$at" "$log" >&2; return 2; }
  printf '%s\n' "$actual"
}
# Per-frame SHA-256 of decoded raw video in the half-open source-PTS window
# [start, start+duration). Prints "<pts_relative_to_requested_start>\t<sha256>"
# per frame in presentation order. Pass "geometry" as the fourth argument
# to append decoded dimensions and sample aspect ratio for comparison.
# A clean decode is not enough: parameter-set-
# incompatible H.264 concatenation can decode without error yet change pixels,
# so callers compare these hashes with the originals. -fps_mode passthrough and
# -enc_time_base demux keep the container timestamps (including VFR spacing);
# the PTS is relative to the requested start, not reset to the first frame.
video_frame_hashes() {
  local src=$1 start=$2 dur=$3 geometry=${4:-} seek end log out rc
  seek=$(awk -v t="$start" 'BEGIN{printf "%.6f",t-0.000001}')
  end=$(awk -v s="$start" -v d="$dur" 'BEGIN{printf "%.6f",s+d}')
  log=$("$FF" -hide_banner -nostats -loglevel error -xerror -copyts -seek_timestamp 1 -ss "$seek" -i "$src" -map 0:v:0 -an \
    -fps_mode passthrough -enc_time_base demux \
    -vf "trim=start=$start:end=$end" -f framehash -hash sha256 - 2>&1) ||
    { rc=$?; printf '%s\n' "$log" >&2; return "$rc"; }
  out=$(printf '%s\n' "$log" | awk -F, -v start="$start" -v geometry="$geometry" '
    /^#tb 0:[ \t]*/{sub(/^#tb 0:[ \t]*/,"");sub(/\r$/,"");split($0,a,"/");if(a[1]+0>0&&a[2]+0>0){num=a[1]+0;den=a[2]+0}}
    function gcd(a,b,t){while(b){t=a%b;a=b;b=t}return a}
    /^#dimensions 0:[ \t]*/{sub(/^#dimensions 0:[ \t]*/,"");sub(/\r$/,"");if($0 ~ /^[1-9][0-9]*x[1-9][0-9]*$/)dim=$0}
    /^#sar 0:[ \t]*/{sub(/^#sar 0:[ \t]*/,"");sub(/\r$/,"");if($0 ~ /^[0-9]+\/[1-9][0-9]*$/){split($0,a,"/");g=gcd(a[1]+0,a[2]+0);sar=sprintf("%.0f/%.0f",a[1]/g,a[2]/g)}}
    !/^#/ && $1+0==0 && NF>=6 {
      hash=$6; gsub(/[ \t\r]/,"",hash)
      if(num==""||den==""||hash !~ /^[0-9a-f]{64}$/){print "Malformed framehash output (missing #tb or SHA-256)" > "/dev/stderr"; exit 2}
      rel=($3+0)*num/den-(start+0)
      if(rel < -0.0000005){print "Frame PTS precedes requested window start" > "/dev/stderr"; exit 2}
      if(rel < 0)rel=0
      if(geometry=="geometry" && (dim==""||sar=="")){print "Malformed framehash output (missing dimensions or SAR)" > "/dev/stderr";exit 2}
      printf "%.6f\t%s",rel,hash
      if(geometry=="geometry")printf "\t%s@%s",dim,sar
      printf "\n"
    }') || return 2
  [[ -n "$out" ]] || { printf 'No decoded frames from %s in source PTS window [%s, %s)\n' "$src" "$start" "$end" >&2; return 2; }
  printf '%s\n' "$out"
}
