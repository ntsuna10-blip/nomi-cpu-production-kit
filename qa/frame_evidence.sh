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
