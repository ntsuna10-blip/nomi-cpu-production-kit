# Technical notes / 技術說明

Specs, commands, tested versions and measurements for the tools in this kit. If you are new here, start with the [README](README.md).

這裡放規格、指令、實測版本和量測數據。第一次來的話，先看[中文介紹](README.zh-TW.md)會比較輕鬆。指令中英文相同，所以只寫一份；其他重點整理在最後的[中文重點](#中文重點)。

## What each tool does

| Tool | What it does |
|---|---|
| `audio/musicbox_synth.py` | Physically-motivated music-box synth (comb-tine modes, pin click, wooden body, governor flutter). Also renders a **varispeed "unwind"** (pitch and tempo sink together to a stop), a **spin-up**, a church-style **bell** and a **wind-up key ratchet**. No samples and no models. Default tune: *Stille Nacht* (public domain). |
| `fx/particle_fx.py` | Blender (Cycles, **CPU**) procedural RGBA passes, 24 fps, 960×544: `snow_swirl`, `gold_vortex`, `glitter_burst`, `light_ring`. Writes 16-bit PNG frames; the ffmpeg command below turns them into ProRes 4444 with alpha. `light_ring` stops at 72 frames. |
| `qa/clip_qa.sh` | Per-clip QA: ffprobe spec, **ffmpeg `scdet` in-shot cut detection** (an extra cut inside a one-shot clip usually means a reference image leaked or the clip jumps), and first/middle/last frame strips. The TSV reports the first detected cut per clip; a filter failure stops the check instead of reporting no cut. The strip uses actual first/middle/last video timestamps, not total container duration. |
| `qa/vlm_frame.ps1`, `qa/vlm_sweep.sh` | Local frame understanding with the official **Qwen3-VL-4B GGUF + llama.cpp on CPU** (`-ngl 0`, `-c 4096`). `vlm_sweep.sh` samples two frames per `.mp4` (nearest video packet timestamps to 50% and 96% of its timestamp span), not the whole clip. Flags reference sheets and on-screen text or watermarks; set `VLM_PROMPT` to ask your own continuity question. Nothing leaves the machine. |
| `qa/ocr_review.sh` | Incremental **Open Code Review** in delegation mode (no extra API key) for files that are not under git. It builds a throwaway baseline/candidate repo and returns the diff plus rule groups for your coding agent to review. If candidate basenames collide (including case-only differences), input-order directories keep all diffs separate. |
| `portable/` | **Workspace recovery package** (Windows): packs allowlisted scripts and workflows with a SHA-256 manifest, then plans and restores them on another PC. Models and media are indexed, never copied. See the [guide](portable/README.md). Not yet deployed on a separate new PC. |

## Quick start (Windows 11; sample clip QA also tested on Linux)
```bash
# music box (Python 3.10+, numpy scipy soundfile)
python audio/musicbox_synth.py out_audio
# particle pass (Blender 5.x)
blender -b --factory-startup -t 8 --python-exit-code 1 --python fx/particle_fx.py -- out_fx snow_swirl 120
ffmpeg -framerate 24 -i out_fx/snow_swirl_%04d.png -c:v prores_ks -profile:v 4444 -pix_fmt yuva444p10le snow_swirl.mov
# clip QA on rights-free samples
bash examples/make_sample_clips.sh samples && bash qa/clip_qa.sh samples qa_out
# local VLM - Windows only (Git Bash + pwsh 7 on PATH, llama.cpp CPU build, official Qwen3-VL-4B-Instruct Q4_K_M + mmproj Q8_0)
export LLAMA_MTMD_CLI='C:\path\to\llama-mtmd-cli.exe' QWEN3VL_DIR='C:\path\to\Qwen3-VL-4B-Instruct-GGUF'
bash qa/vlm_sweep.sh samples vlm_out 6
# incremental code review (needs `ocr` on PATH, git >= 2.41); review_out must be NEW or EMPTY (never deleted or emptied)
bash qa/ocr_review.sh review_out old/file.py=new/file.py
```
When compositing a particle pass, overlay it with alpha and add a blurred copy as glow. Do not `blend=screen` a yuva stream directly; it shifts colours to magenta.

## Tested environment (2026-12-23)

| Tool | Verified on | Not verified |
|---|---|---|
| musicbox_synth, particle_fx, ocr_review | Windows 11 + Git Bash (bash scripts), Python 3.11, Blender 5.3 | Linux, macOS, WSL (plain bash/Python, likely portable but **untested**) |
| clip_qa, make_sample_clips | Windows 11 + Git Bash; Linux (FFmpeg 7.1.6, sample clips without `column`, 2026-12-25) | macOS, WSL |
| vlm_frame, vlm_sweep | Windows 11 + Git Bash + PowerShell 7 | Linux, macOS, WSL (`vlm_sweep.sh` needs `cygpath` and stops elsewhere) |

- Windows 11, Ryzen 7 7700, 64 GB RAM, RTX 5070 12 GB. The GPU is not used by any tool here.
- Git Bash 2.56, PowerShell 7, Python 3.11.18 (numpy 2.4.6, scipy 1.17.1, soundfile 0.14.0), FFmpeg n9.0.2, Blender 5.3, llama.cpp b13656 (CPU x64), open-code-review v1.15.1.
- Measured:
  - Qwen3-VL-4B Q4_K_M on CPU: about 11–14 s per frame, 5.4 GB peak RAM.
  - Particle pass: about 0.8 s per frame on 8 threads.
  - Music box: a few seconds per stem.

## Known limitations
- Frame selection uses the first video stream's packet timestamps; FFmpeg `showinfo` confirms the decoded source PTS (presentation timestamp). The clip TSV appends requested and actual PTS for all three samples; its original `seconds` column remains the container duration. Cut time uses the same source PTS scale. VLM JSONL records `source_clip`, `requested_source_pts`, and `actual_source_pts`; its `seconds` field is inference time, not a frame time. These are source timestamps in seconds, not edited-timeline timestamps. If usable packet timestamps or decoded frames are unavailable, the check stops rather than guessing. This is visual evidence only; it does not check audio continuity, lip sync or story causality.
- **Experimental**, provided as is. No maintenance commitment.
- VLM answers are screening hints, not a verdict. Small or distant subjects produce false flags; a human must review any FLAG. A model's text output is not "watching" the film. A sweep needs a new or empty output directory; missing frames, failed inference and incomplete answers are errors, never a pass. Linux shell failure paths were exercised with stand-ins, not actual model inference.
- No listening test is implied for the synthesized audio. A synthetic pulse verified the once-only tail correction, not the whole track. Judge it by ear.
- Without `-c 4096`, llama.cpp may size the KV cache to the model's training length and use 25–30 GB of RAM.
- `vlm_frame.ps1` and `vlm_sweep.sh` are **Windows-only** as tested (PowerShell 7 `ProcessStartInfo.ArgumentList`, `cygpath`, Windows model paths). Only the Qwen3-VL **4B** size was tested.
- `ocr_review.sh` checks Git and OCR dependencies before writing, and only writes into a new or empty output directory. It refuses roots, drive roots, `.`/`..` and any folder that contains its inputs. It never deletes anything. The missing-OCR retry was exercised on Linux, not a complete review.

## 中文重點

**測試環境（2026-12-23）：** Windows 11、Ryzen 7 7700、64 GB 記憶體。電腦裡有 RTX 5070，但這些工具都沒有用到它。軟體版本請看上面的英文清單。

| 工具 | 測過 | 還沒測 |
|---|---|---|
| 八音盒、Blender 特效、程式審閱 | Windows 11、Git Bash、Python 3.11、Blender 5.3 | Linux、macOS、WSL。照寫法看應該能用，但沒有實際試過 |
| 鏡頭檢查、範例影片 | Windows 11、Git Bash；Linux（FFmpeg 7.1.6，無 `column`，2026-12-25） | macOS、WSL |
| 本機看圖 | Windows 11、Git Bash、PowerShell 7，只測過 Qwen3-VL 4B | Linux、macOS、WSL。`vlm_sweep.sh` 需要 `cygpath`，找不到就會停下來 |

**實測速度：**

- 本機看圖：每張約 11–14 秒，記憶體最多用到約 5.4 GB。
- Blender 特效：用 8 個執行緒，每張約 0.8 秒。
- 八音盒：每個音檔幾秒鐘。

**使用時要注意：**

- 看圖時請保留 `-c 4096`。少了它，llama.cpp 可能會用掉 25–30 GB 記憶體。
- 看圖只抽影像串流時間範圍約 50% 與 96% 的兩格，其他時間點的問題看不到。回報實際來源 PTS 與所請 PTS（秒）；推理耗時另列。鏡頭檢查的三格與跳切時間也採同一來源 PTS，不受較長音軌影響。沒有可靠時間或解出畫格時停止，而非猜測。這些不是正式剪輯時間軸上的時間，也不是完整影音、對嘴或敘事驗收。被標記的畫面請再看一次。
- 疊特效時，用透明通道覆蓋，再加一層模糊的複本當光暈。不要直接用 `blend=screen`，顏色會偏洋紅。
- `ocr_review.sh` 只會寫進新的或空的資料夾，不會刪除任何檔案。若候選檔案同名（包含大小寫差異），以輸入順序的編號目錄保留每一組差異，不會互相覆蓋。
