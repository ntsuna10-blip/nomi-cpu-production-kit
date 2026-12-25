#!/usr/bin/env bash
# Incremental Open Code Review (alibaba/open-code-review, delegation mode: no OCR LLM/key) for files that live outside git.
# usage: bash ocr_review.sh <new_or_empty_out_dir> <baseline_file>=<candidate_file> [...]
# Builds a throwaway repo in <out_dir>: commit 1 = baselines, commit 2 = candidates (bytes preserved, autocrlf off),
# then prints `ocr delegate preview` + `ocr delegate rule` for commit 2 and the plain patch. The host agent reviews
# only that diff with the returned rules; deploy from the candidate files, never from the repo checkout.
# Safety: <out_dir> must not exist yet or be an EMPTY directory; it is never deleted or emptied by this script.
set -euo pipefail
die(){ echo "ocr_review: $*" >&2; exit 2; }
[ $# -ge 2 ] || die "usage: ocr_review.sh <new_or_empty_out_dir> <baseline>=<candidate> [...]"
OCR=${OCR:-ocr}; O="$1"; shift
PY=$(command -v python3 || command -v python) || die "python not found"
command -v git >/dev/null 2>&1 || die "git not found (install Git 2.41 or later)"
command -v "$OCR" >/dev/null 2>&1 || die "ocr not found: $OCR (install @alibaba-group/open-code-review from the official npm package, then retry)"
case "$O" in ""|"/"|"//"|"."|".."|[A-Za-z]:|[A-Za-z]:/|[A-Za-z]:\\|/[A-Za-z]|/[A-Za-z]/) die "refusing out_dir '$O' (empty, root or drive root)";; esac
abs(){ (cd "$(dirname "$1")" && echo "$(pwd -P)/$(basename "$1")"); }
args=(); for p in "$@"; do
  [ "${p#*=}" != "$p" ] || die "argument '$p' is not <baseline>=<candidate>"
  b="${p%%=*}"; c="${p#*=}"; [ -f "$b" ] || die "baseline not found: $b"; [ -f "$c" ] || die "candidate not found: $c"
  args+=("$(abs "$b")=$(abs "$c")"); done
set -- "${args[@]}"
# A flat baseline/candidate repo would overwrite inputs sharing a basename.
# Only in that case, keep every pair in its own input-order directory.
names=(); numbered=0; name_count=0
# Bash 3.2 has nocasematch but not the lowercase parameter expansion.
# Scope it to the literal basename comparison; later path checks keep their original behavior.
restore_nocasematch=0
if ! shopt -q nocasematch; then shopt -s nocasematch; restore_nocasematch=1; fi
for p in "$@"; do
  n=$(basename -- "${p#*=}")
  for ((i=0; i<name_count; i++)); do [[ "$n" != "${names[$i]}" ]] || numbered=1; done
  names[$name_count]="$n"; name_count=$((name_count+1))
done
if (( restore_nocasematch )); then shopt -u nocasematch; fi
if (( numbered )); then
  for ((i=0; i<name_count; i++)); do names[$i]="$((i+1))/${names[$i]}"; done
fi
if [ -e "$O" ]; then
  [ -d "$O" ] || die "out_dir exists and is not a directory: $O"
  [ -z "$(ls -A "$O")" ] || die "out_dir is not empty: $O (use a new or empty directory)"
else
  mkdir -p "$O"
fi
OA=$(cd "$O" && pwd -P)
case "$OA" in "/"|/[A-Za-z]) die "refusing root out_dir '$OA'";; esac
for p in "$@"; do for f in "${p%%=*}" "${p#*=}"; do d=$(dirname "$f")
  case "$d/" in "$OA"/*) die "out_dir '$OA' is (or contains) the folder of input $f";; esac; done; done
cd "$OA"; git init -q; git config core.autocrlf false; git config user.name review; git config user.email review@localhost
i=0; for p in "$@"; do
  b="${p%%=*}"; n="${names[$i]}"; [[ "$n" != */* ]] || mkdir -p -- "$(dirname -- "$n")"
  cp -- "$b" "$n"; i=$((i+1))
done
git add -A; git commit -qm baseline
i=0; for p in "$@"; do c="${p#*=}"; cp -- "$c" "${names[$i]}"; i=$((i+1)); done
git add -A; git commit -qm candidate
"$OCR" delegate preview --format json -c HEAD > preview.json
"$OCR" delegate rule --format json -c HEAD "${names[@]}" > rules.json
git --no-pager show --no-ext-diff --no-textconv --no-color HEAD > change.patch
"$PY" -c "import json;p=json.load(open('preview.json'));r=json.load(open('rules.json'));print('reviewable',[(f['path'],f['insertions'],f['deletions']) for f in p['reviewable_files']],'excluded',p['excluded_files']);print('rule groups',[(g['pattern'],g['files']) for g in r['groups']])"
