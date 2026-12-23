#!/usr/bin/env bash
# Builds two synthetic, rights-free sample clips with ffmpeg test sources:
#   one_shot.mp4   - a single continuous shot (clip_qa should report no in-shot cut)
#   with_jump.mp4  - two different sources joined at 2.0 s (clip_qa should report an in-shot cut at ~2.0 s)
set -euo pipefail
O="${1:-samples}"; FF=${FF:-ffmpeg}; mkdir -p "$O"
"$FF" -v error -y -f lavfi -i "testsrc2=size=960x544:rate=24:duration=4" -pix_fmt yuv420p "$O/one_shot.mp4"
"$FF" -v error -y -f lavfi -i "testsrc2=size=960x544:rate=24:duration=2" -f lavfi -i "mandelbrot=size=960x544:rate=24" \
  -filter_complex "[1]trim=duration=2,setpts=PTS-STARTPTS[b];[0][b]concat=n=2:v=1[v]" -map "[v]" -pix_fmt yuv420p "$O/with_jump.mp4"
echo "samples in $O"
