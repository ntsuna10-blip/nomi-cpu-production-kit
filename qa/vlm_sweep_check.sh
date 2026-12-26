#!/usr/bin/env bash
# Route check for vlm_sweep.sh on Linux: real FFmpeg on a tiny synthetic clip, MOCK PowerShell/cygpath/llama and
# placeholder model files. It never runs vlm_frame.ps1 or a model, so a pass is not VLM evidence.
# usage: bash qa/vlm_sweep_check.sh
set -euo pipefail
[[ "$(uname -s)" = Linux ]] || { echo "vlm_sweep_check: Linux only" >&2; exit 2; }
SW="$(cd "$(dirname "$0")" && pwd)/vlm_sweep.sh"
T=$(mktemp -d); trap 'rm -rf "$T"' EXIT
mkdir -p "$T/clips" "$T/models dir" "$T/win" "$T/badwin" "$T/emptywin" "$T/imgwin"
ffmpeg -v error -f lavfi -i testsrc2=s=64x36:r=10:d=1 -c:v mpeg4 "$T/clips/a b.mp4"
for m in Qwen3VL-4B-Instruct-Q4_K_M.gguf mmproj-Qwen3VL-4B-Instruct-Q8_0.gguf; do echo placeholder > "$T/models dir/$m"; done
cat > "$T/pwsh-mock" <<'M'
#!/usr/bin/env bash
printf '%s\n' "$@" >> "$ARGLOG"
[[ -z "${MOCK_FAIL:-}" ]] || { echo "mock pwsh failed" >&2; exit 7; }
printf '{"image":"mock.png","seconds":0,"exit":%s,"answer":"{\\"reference_sheet\\":false,\\"text_or_watermark\\":false,\\"scene\\":\\"MOCK\\"}"}\n' "${MOCK_EXIT:-0}"
M
printf '#!/bin/sh\nexit 99\n' > "$T/llama-mock"
printf '#!/bin/sh\nprintf "W:%%s\\n" "$2" | tr / "\\\\\\\\"\n' > "$T/win/cygpath"
printf '#!/bin/sh\nexit 1\n' > "$T/badwin/cygpath"
printf '#!/bin/sh\nexit 0\n' > "$T/emptywin/cygpath"
printf '#!/bin/sh\ncase "$2" in *.png) exit 1;; esac\nprintf "%%s\n" "$2"\n' > "$T/imgwin/cygpath"
chmod +x "$T/pwsh-mock" "$T/llama-mock" "$T"/*win/cygpath
cp "$T/pwsh-mock" "$T/pwsh.EXE"; ln -s pwsh.EXE "$T/pwsh-link"; cp "$T/llama-mock" "$T/llama.exe"
export ARGLOG="$T/args" PW="$T/pwsh-mock" LLAMA_MTMD_CLI="$T/llama-mock" QWEN3VL_DIR="$T/models dir"
n=0
# run <name> <expected rc> <none|receipts expected> <stderr/stdout text> [env args...]
run() {
  local name=$1 want=$2 lines=$3 text=$4 rc=0 got; shift 4; n=$((n+1)); O="$T/out dir $n"; : > "$ARGLOG"
  env "$@" bash "$SW" "$T/clips" "$O" 2 > "$T/log" 2>&1 || rc=$?
  if [[ $lines = none ]]; then [[ ! -e "$O" ]] && got=none || got=output; elif [[ -f "$O/sweep.jsonl" ]]; then got=$(wc -l < "$O/sweep.jsonl"); else got=0; fi
  if [[ $rc != "$want" || $got != "$lines" ]] || ! grep -qF -- "$text" "$T/log"; then
    echo "FAIL $name: rc=$rc want=$want receipts=$got want=$lines"; cat "$T/log"; exit 1; fi
  echo "ok   $name (exit $rc, receipts $got)"
}
has() { grep -qxF -- "$1" "$ARGLOG" || { echo "FAIL: argument not passed: $1"; cat "$ARGLOG"; exit 1; }; }
run "linux POSIX paths (mock)" 0 2 "screened (no flags)"
has "${SW%/*}/vlm_frame.ps1"; has "$O/a b_0.5.png"; has "$O/a b_0.96.png"
run "windows cygpath paths (mock)" 0 2 "screened (no flags)" PATH="$T/win:$PATH" LLAMA_MTMD_CLI= QWEN3VL_DIR=
p="W:${SW%/*}/vlm_frame.ps1"; has "${p//\//\\}"; p="W:$O/a b_0.5.png"; has "${p//\//\\}"
run "native exit in receipt" 2 2 "native VLM exit missing or nonzero" MOCK_EXIT=3
run "PowerShell failure" 7 1 "mock pwsh failed" MOCK_FAIL=1
run "missing PowerShell" 2 none "dependency not found" PW="$T/absent"
run "missing llama" 2 none "native executable not found" LLAMA_MTMD_CLI="$T/absent"
run "Windows pwsh.exe" 2 none "Windows executable is not supported" PW="$T/pwsh.EXE"
run "symlink to pwsh.exe" 2 none "Windows executable is not supported" PW="$T/pwsh-link"
run "Windows llama.exe" 2 none "Windows executable is not supported" LLAMA_MTMD_CLI="$T/llama.exe"
run "QWEN3VL_DIR unset" 2 none "set QWEN3VL_DIR" -u QWEN3VL_DIR
run "model files missing" 2 none "model file missing" QWEN3VL_DIR="$T"
run "cygpath fails" 2 none "path translation failed" PATH="$T/badwin:$PATH"
run "cygpath prints nothing" 2 none "path translation failed" PATH="$T/emptywin:$PATH"
printf '#!/bin/sh\necho MINGW64_NT\n' > "$T/uname"; chmod +x "$T/uname"
run "cygpath fails on a frame path" 2 0 "path translation failed" PATH="$T/imgwin:$PATH"
[[ ! -s "$ARGLOG" ]] || { echo "FAIL: PowerShell ran after failed translation"; exit 1; }
run "Git Bash without cygpath" 2 none "cygpath not found" PATH="$T:$PATH"
echo "PASS: routing and failure checks only; PowerShell and inference were mocks"
