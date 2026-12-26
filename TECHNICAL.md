# Technical notes / 技術說明

Specs, commands, tested versions and measurements for the tools in this kit. If you are new here, start with the [README](README.md).

這裡放規格、指令、實測版本和量測數據。第一次來的話，先看[中文介紹](README.zh-TW.md)會比較輕鬆。指令中英文相同，所以只寫一份；其他重點整理在最後的[中文重點](#中文重點)。

## What each tool does

| Tool | What it does |
|---|---|
| `audio/musicbox_synth.py` | Physically-motivated music-box synth (comb-tine modes, pin click, wooden body, governor flutter). Also renders a **varispeed "unwind"** (pitch and tempo sink together to a stop), a **spin-up**, a church-style **bell** and a **wind-up key ratchet**. No samples and no models. Default tune: *Stille Nacht* (public domain). |
| `fx/particle_fx.py` | Blender (Cycles, **CPU**) procedural RGBA passes, 24 fps, 960×544: `snow_swirl`, `gold_vortex`, `glitter_burst`, `light_ring`. Writes 16-bit PNG frames; the ffmpeg command below turns them into ProRes 4444 with alpha. `light_ring` stops at 72 frames. |
| `qa/clip_qa.sh` | Per-clip QA: ffprobe spec, **ffmpeg `scdet` scene-change detection** (a hit in a one-shot clip needs review: it may be a leaked reference image, a jump, an intended cut or fast motion), and first/middle/last frame strips. The TSV reports the first detected change per clip; a filter failure stops the check instead of reporting no change. The strip uses actual first/middle/last video timestamps, not total container duration. Choose a new or empty output directory; the script refuses to overwrite previous or partial evidence. Optionally supply a TSV of corresponding unchanged source and output windows to compare decoded frame hashes and relative PTS. |
| `qa/vlm_frame.ps1`, `qa/vlm_sweep.sh` | Local frame understanding with the official **Qwen3-VL-4B GGUF + llama.cpp on CPU** (`-ngl 0`, `-c 4096`). `vlm_sweep.sh` samples two frames per `.mp4` (nearest video packet timestamps to 50% and 96% of its timestamp span), not the whole clip. Flags reference sheets and on-screen text or watermarks; set `VLM_PROMPT` to ask your own continuity question. Required native FFmpeg, ffprobe, PowerShell and Python entry points are checked before creating evidence. Nothing leaves the machine. |
| `qa/ocr_review.sh` | Incremental **Open Code Review** in delegation mode (no extra API key) for files that are not under git. It builds a throwaway baseline/candidate repo and returns the diff plus rule groups for your coding agent to review. If candidate basenames collide (including case-only differences), input-order directories keep all diffs separate. Matching uses Bash's native scoped case-insensitive comparison rather than Bash 4-only lowercasing syntax; tested with Bash 5.2 in compatibility mode, not a separate Bash 3.2 installation. |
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
# local VLM - Windows (Git Bash + pwsh 7 on PATH, llama.cpp CPU build, official Qwen3-VL-4B-Instruct Q4_K_M + mmproj Q8_0)
export LLAMA_MTMD_CLI='C:\path\to\llama-mtmd-cli.exe' QWEN3VL_DIR='C:\path\to\Qwen3-VL-4B-Instruct-GGUF'
bash qa/vlm_sweep.sh samples vlm_out 6
# Linux: same sweep with already installed native pwsh 7 + llama.cpp CPU build (real inference untested); set PW=/path/to/pwsh if not on PATH
export LLAMA_MTMD_CLI=/path/to/llama-mtmd-cli QWEN3VL_DIR=/path/to/Qwen3-VL-4B-Instruct-GGUF
bash qa/vlm_sweep.sh samples vlm_out 6
bash qa/vlm_sweep_check.sh   # Linux route/failure check with mocks; no PowerShell, model or inference
# incremental code review (needs `ocr` on PATH, git >= 2.41); review_out must be NEW or EMPTY (never deleted or emptied)
bash qa/ocr_review.sh review_out old/file.py=new/file.py
```
When compositing a particle pass, overlay it with alpha and add a blurred copy as glow. Do not `blend=screen` a yuva stream directly; it shifts colours to magenta.

### Checking a retained picture after a cut or concatenation

A clean decoder exit and matching timestamps do not guarantee identical pixels. If a cut is meant to preserve a particular video interval, list the matching source and output windows explicitly (no header; fields separated by a tab):

```text
clip_id<TAB>original<TAB>original_start<TAB>clip_start<TAB>duration
```

Here `clip_id` is the output clip's basename without `.mp4`; the starts and duration are seconds in each video's original PTS timebase. For example, a two-second unchanged interval beginning at source PTS 0 and output PTS 2:

```bash
printf 'cut	%s	0	2	2
' /path/to/original.mp4 > frame_refs.tsv
bash qa/clip_qa.sh clips new_qa_out "" frame_refs.tsv
```

The optional check produces `frame_hash.tsv` and returns 2 for mismatching frame counts, relative timestamps, decoded dimensions, sample aspect ratio, SHA-256 of decoded video frames or final-frame duration. That duration runs to the next packet PTS, or for the last picture uses its packet duration, clipped to the requested window; if it is unavailable the row is `UNKNOWN_DURATION` (not verified) and also returns 2. The two durations are appended as columns 13 and 14. Geometry mismatches also print the original and candidate geometry; the existing 12 TSV fields and raw hashes remain unchanged. The framehash output can silently scale a later differently sized frame to the first output dimensions. For this reason the geometry check now observes each decoded frame after the requested window trim and before the framehash output conversion, and refuses a window if a frame's size or sample aspect ratio differs from the output geometry, or if the evidence count is incomplete. A static subwindow can still pass. This is a conservative check, not variable-resolution equivalence or a complete display-metadata comparison. Omitting it retains the existing QA behavior. It is for regions expected to be pixel-identical, not intentional re-encoding, compositing or artistic changes. Timestamps are reported relative to the requested start, at microsecond precision; they are not reset to the first frame. It neither compares audio nor replaces real viewing. Windows FFmpeg 9 synthetic H.264 parameter-set mismatch passed ordinary full decode but failed the new check; identical remux and compatible concat passed. A same-pixel timestamp and VFR counterexample also failed. On Linux FFmpeg 7.1.6, 12/12 identical synthetic frames passed; changed color failed, and a 20.020 ms offset remained visible to the native frame hash helper.

### Keeping a finished shot while fixing its sound or effects

When a shot already works, retain that picture instead of passing it through another video generator. A new sound effect can be an independent stem. Match its intended start and duration to the source video PTS, then copy the original video and audio streams. For example, the following command uses a separate output, one original audio track and a new PCM16 WAV stem intended to start at source PTS 2.0 s. Substitute the actual offset and map additional tracks as needed:

```bash
ffmpeg -n -copyts -i original.mp4 -itsoffset 2 -i aligned.wav \
  -map 0:v:0 -map 0:a:0 -map 1:a:0 -c copy -c:a:1 alac \
  -avoid_negative_ts disabled with-sfx.mp4
```

On FFmpeg 7.1.6 we exercised this with existing synthetic signals, not a film: all 12 original video packets and 189 original audio packets matched in timestamps, duration and payload hashes, including the original AAC priming metadata. The new mono 48 kHz PCM16 stem decoded back to the same 48,000 samples from ALAC. In the same exercise, re-encoding the new stem as AAC shifted the packet start from 2 s to about 1.978 s. Encoder priming matters: a matching container duration is not proof of sync. Check source packet PTS/DTS and payload hashes with `ffprobe -show_packets -show_data_hash sha256`; compare decoded samples and the intended timeline offset separately. PCM or ALAC is useful for lossless working stems, not a guarantee for every sample format or container. Listen to the cut at normal speed.

When a transparent effect is shorter than its background, set the overlay's end behaviour explicitly. For compatible straight-alpha sources start with `overlay=format=rgb:alpha=straight:eof_action=pass:repeatlast=0` if preserving 8-bit RGB matters, or a compatible 4:4:4/10-bit pipeline for higher precision. Don't convert to 4:2:0 prematurely, and don't assume a premultiplied pass uses straight alpha. Inspect the last intended visible frame and its alpha, not merely its RGB colours. Our Blender synthetic ring had visible alpha at frame 24 and none at 60; that is a technical finding, not an artistic viewing test.

A simple production habit helped both editing and automation: leave good takes alone, preserve source evidence, and use the smallest working adjustment. Do not treat successful rendering, a transcript or a few checked frames as a film review. [Randy Thom](https://randythom.blog/2017/05/05/designing-a-movie-for-sound/) offers a useful guiding idea: make space for sound to shape the script, performances and editing, rather than waiting to decorate finished pictures. That is an artistic approach, not an automatic check.

### A small check for music repainting

[acestep.cpp](https://github.com/ServeurpersoCom/acestep.cpp) has an original-waveform splice in its audio-input repaint path, in addition to latent splicing. The source region is on a 25 Hz latent grid (40 ms, or 1,920 samples at 48 kHz). If preserving existing PCM matters, use original 48 kHz stereo audio and `wav32`; providing a source latent as well takes the latent route instead. Choose actual grid-aligned boundaries or retain original PCM outside the intended edit on the independent timeline. Listen to the joins: a hard splice does not guarantee a good musical transition.

We compiled the upstream `src/audio-io.h` at [dea01b49](https://github.com/ServeurpersoCom/acestep.cpp/tree/dea01b490beb0a58dfd6d4b8d37bfb8392236176) with C++17. A numeric, non-musical test round-tripped 12 finite stereo float samples bit for bit (including values outside full scale), converted four non-finite values to zero, and left the input array unchanged. This verifies WAV32 IO, not a full repaint, music generation, GPU acceleration or artistic quality. Avoid clipping in the delivered mix. Use original or otherwise authorized music sources.

### Getting a depth guide from Blender without estimating depth twice

If you already have the camera and objects in Blender, use the renderer's depth pass rather than asking a model to infer their depth again. Enable the View Layer Z pass; connect Render Layers **Depth** to a clamped **Map Range** with a fixed near/far range for the shot, mapping near to 1 and far to 0. Keep the raw Z separately as 32-bit OpenEXR. For the guide PNG, use RGB with the File Output node's color management set to Override / Raw, so it carries data rather than the beauty render's display transform.

This was exercised with Blender 4.3.2 Cycles CPU and two existing technical camera views at 64×64. With near/far set to 2/15 scene units, the center Z values 7.036788 and 4.960938 mapped to 156/255 and 197/255 respectively, and the no-hit background (Z=1e10) mapped to black. These are example ranges for that scene, not settings to copy into every shot. Keep the range fixed across a continuous shot to avoid flicker; use the corresponding camera, dimensions, frame count and FPS, and check for invalid or missing Z. Depth is not object identity, transparency, hidden geometry or an occlusion-complete scene.

[LTX Union Control](https://docs.ltx.io/open-source-model/feature-guides/structural-control/union-control/) expects lighter near and darker far for depth guidance. If the compatible workflow accepts an already prepared guide, bypass only its depth estimator and keep its original sizing, frame timing and reference-guide conditioning. We verified the Blender export, not LTX inference or the film's artistic result. Do not mix incompatible VAE, LoRA or workflow versions.

## Tested environment (2026-12-23)

| Tool | Verified on | Not verified |
|---|---|---|
| musicbox_synth, particle_fx, ocr_review | Windows 11 + Git Bash (bash scripts), Python 3.11, Blender 5.3; Linux partial checks: synthetic pulse, Blender 4.3.2 invalid-argument exit, Git review pairs with delegate stand-in | Full Linux workflows, macOS, WSL |
| clip_qa, make_sample_clips | Windows 11 + Git Bash; Linux (FFmpeg 7.1.6, sample clips without `column`, 2026-12-25) | macOS, WSL |
| vlm_frame, vlm_sweep | Windows 11 + Git Bash + PowerShell 7 | Real PowerShell/model run on Linux or WSL (Linux paths and failures checked with mocks only); macOS (`vlm_sweep.sh` stops) |

- Windows 11, Ryzen 7 7700, 64 GB RAM, RTX 5070 12 GB. The GPU is not used by any tool here.
- Git Bash 2.56, PowerShell 7, Python 3.11.18 (numpy 2.4.6, scipy 1.17.1, soundfile 0.14.0), FFmpeg n9.0.2, Blender 5.3, llama.cpp b13656 (CPU x64), open-code-review v1.15.1.
- Measured:
  - Qwen3-VL-4B Q4_K_M on CPU: about 11–14 s per frame, 5.4 GB peak RAM.
  - Particle pass: about 0.8 s per frame on 8 threads.
  - Music box: a few seconds per stem.

## Known limitations
- Frame selection uses the first video stream's packet timestamps; FFmpeg `showinfo` confirms the decoded source PTS (presentation timestamp). The clip TSV appends requested and actual PTS for all three samples; its original `seconds` column remains the container duration. Cut time uses the same source PTS scale. VLM JSONL records `source_clip`, `requested_source_pts`, and `actual_source_pts`; its `seconds` field is inference time, not a frame time. On native inference failure, the local JSONL keeps stderr separately from the answer for troubleshooting; keep raw diagnostic receipts private because paths or other local data may appear. These are source timestamps in seconds, not edited-timeline timestamps. If usable packet timestamps or decoded frames are unavailable, the check stops rather than guessing. Both FFmpeg evidence paths use native `-xerror`: a decoding error can otherwise leave FFmpeg with exit status zero and a misleadingly clean result. The scene scan checks the selected video stream; the local frame extractor checks only the region it decodes, not the entire clip. On FFmpeg 7.1.6 a damaged H.264 packet at source PTS 0.25 s produced a decoder error but exit 0 before this correction; both evidence paths now return the native nonzero code (183 in that test). Three clean test clips with long audio, a shifted start and variable frame timing retained their original source PTS. This is visual evidence only; it does not check audio continuity, lip sync or story causality.
- **Experimental**, provided as is. No maintenance commitment.
- VLM answers are screening hints, not a verdict. Small or distant subjects produce false flags; a human must review any FLAG. A model's text output is not "watching" the film. A sweep needs a new or empty output directory; missing frames, failed inference and incomplete answers are errors, never a pass. Linux shell failure paths were exercised with stand-ins, not actual model inference.
- No listening test is implied for the synthesized audio. A synthetic pulse verified the once-only tail correction, not the whole track. Judge it by ear.
- Without `-c 4096`, llama.cpp may size the KV cache to the model's training length and use 25–30 GB of RAM.
- `vlm_frame.ps1` and `vlm_sweep.sh` have run a real model **only on Windows** (`cygpath`, Windows model paths). Without `cygpath`, the sweep accepts only Linux with native `pwsh`, `llama-mtmd-cli` and POSIX paths, and checks the executables and 4B model files before writing. Inside WSL use native Linux builds: Windows `.exe` tools are refused, because they would also need translated model paths and environment variables forwarded through `WSLENV`. Only the Qwen3-VL **4B** size was tested.
- `ocr_review.sh` checks Git and OCR dependencies before writing, and only writes into a new or empty output directory. It refuses roots, drive roots, `.`/`..` and any folder that contains its inputs. It never deletes anything. The missing-OCR retry was exercised on Linux, not a complete review.

## Optional local director model (separate from the CPU kit)

We ran [Basalt 0.11.0](https://github.com/jesdga95/basalt/releases/tag/v0.11.0) with nokeep's [Qwen4-35B-A3B-Unbound v2.0 NVFP4 / IQ4_NL PLE](https://huggingface.co/nokeepai/Qwen4-35B-A3B-Unbound-Basalt) on Windows with a single 12 GiB NVIDIA Blackwell GPU and 64 GB system RAM. This is an optional **GPU-assisted** tool, not a CPU-kit dependency or a replacement for complete audiovisual review. No runtime or weights are bundled here.

- Follow the [native installation guide](https://github.com/jesdga95/basalt/blob/v0.11.0/docs/install.md). Download the official Windows x64 release archive, verify its SHA-256, then extract it. Its verified SHA-256 is `9858b53058cb57808cb44b49049cc90360767dee3efe430eceeefa06fdb1db65`. Inside the extracted package, use an existing compatible Python 3.12–3.14 installation and `uv sync --locked`. The existing CUDA 13 cuBLAS and FFmpeg 9 shared DLL directories can be added to this process's PATH; no driver or Toolkit reinstall is necessary when those libraries already work.
- Get only `Qwen4-35B-A3B-Unbound-NVFP4.basalt`, `basalt_IQ4_NL.json` and `SHA256SUMS.txt` from the model repository. Check the complete 34,384,265,959-byte pack with `Get-FileHash -Algorithm SHA256` against its published value: `68ac06616b077ab8672b28d4c258fc2a2562acf55e62c54cfa10f2e6d1c8c2b8`. Retain upstream license and NOTICE requirements.
- Adapt the supplied model config to a real local path. The tested settings were `kv: "int8"`, `max-context: 32768`, `vision: "dynamic"`, `max-running: 1`, `idle-unload: 300`, and in the engine section `ram-reserve-mib: 12288`, `ple-io: "ram"`, `spec: 4`. These are one working configuration, not requirements or performance guarantees. Set the server host to `127.0.0.1` and use an available local port (8080 in the example). Do not expose an unauthenticated model or management interface to your LAN; keep tool execution and independent safety/approval checks outside the model.
- Native commands from the extracted package folder:

```powershell
.\bin\basalt.exe config check .\basalt_config.json
.\bin\basalt.exe doctor --config .\basalt_config.json
.\bin\basalt.exe serve --config .\basalt_config.json
# With the config on localhost:8080, in another local shell:
Invoke-RestMethod http://127.0.0.1:8080/health
```

Wait for the actual loaded state, then test the required language, a small lawful image, and a harmless read-only tool call with a result returned to the model. Native `/v1/unload` is available to release resources without modifying other services (use the configured alias in the request). Only retire an old model or its dependencies after the real client handover, and preserve shared tooling.

Actual synthetic checks on 2026-12-26: a Traditional Chinese two-line dialogue, the shape/colour of a red circle and blue square, a structured tool-call round trip, and a client smoke request all returned correctly. For the 36-token dialogue, the engine reported 108.6 tokens/s and 10 of 48 draft tokens accepted; this is one short request, not a comparative benchmark. GPU usage was about 10.7 GiB loaded and under 0.5 GiB after unloading; available system RAM rose from about 18 GiB to 49 GiB. Host memory commit and GPU memory are distinct. The runtime reported that its 10.73 GiB embedding table could be paged rather than locked under the existing Windows process integrity settings; we left those settings unchanged. The runtime also refused its default cache directory; resolving the documented writable cache location for the process fixed startup without weakening permissions. These checks do not establish general model quality, long-video understanding, full-scene continuity or artistic acceptance.

## 中文重點

- 另有選用的本機導演模型 Basalt 0.11.0：RTX 5070 12GB 已實測單模型中文、微型 Vision、唯讀工具往返及推測解碼。保留原生 localhost 與獨立安全邊界，不把小圖辨識或短文字速度當成電影觀影能力；這不是 CPU 工具套件的必要依賴。官方安裝、完整權重雜湊與已驗證限制見上一節。

**測試環境（2026-12-23）：** Windows 11、Ryzen 7 7700、64 GB 記憶體。電腦裡有 RTX 5070，但這些工具都沒有用到它。軟體版本請看上面的英文清單。

| 工具 | 測過 | 還沒測 |
|---|---|---|
| 八音盒、Blender 特效、程式審閱 | Windows 11、Git Bash、Python 3.11、Blender 5.3；Linux 部分驗證：合成脈衝、Blender 4.3.2 錯誤退出、真 Git 差異及審閱替身 | Linux 完整流程、macOS、WSL |
| 鏡頭檢查、範例影片 | Windows 11、Git Bash；Linux（FFmpeg 7.1.6，無 `column`，2026-12-25） | macOS、WSL |
| 本機看圖 | Windows 11、Git Bash、PowerShell 7，只測過 Qwen3-VL 4B | Linux、WSL 的真 PowerShell 與模型（Linux 路徑與失敗處理只用替身檢查）；WSL 請用原生 Linux 版，不接受 Windows `.exe`；macOS 會停下來 |

**實測速度：**

- 本機看圖：每張約 11–14 秒，記憶體最多用到約 5.4 GB。
- Blender 特效：用 8 個執行緒，每張約 0.8 秒。
- 八音盒：每個音檔幾秒鐘。

**使用時要注意：**

- 看圖時請保留 `-c 4096`。少了它，llama.cpp 可能會用掉 25–30 GB 記憶體。
- 看圖只抽影像串流時間範圍約 50% 與 96% 的兩格，其他時間點的問題看不到。回報實際來源 PTS 與所請 PTS（秒）；推理耗時另列。鏡頭檢查的三格與跳切時間也採同一來源 PTS，不受較長音軌影響。沒有可靠時間或解出畫格時停止，而非猜測。兩個 FFmpeg 證據入口採原生 `-xerror`，避免部分解碼錯誤仍回傳成功；局部抽格只能證明實際解碼的區域。這些不是正式剪輯時間軸上的時間，也不是完整影音、對嘴或敘事驗收。被標記的畫面請再看一次。
- 疊特效時，用透明通道覆蓋，再加一層模糊的複本當光暈。不要直接用 `blend=screen`，顏色會偏洋紅。若特效較短，明確設定結束後不重覆最後一格，並檢視 alpha；區分預乘與直通 alpha，避免中間階段提前將色彩降採樣為 4:2:0。
- ACE-Step.cpp 原生 WAV32 讀寫已用非音樂數值樣本核對有限樣本位元一致；原生局部音樂重繪若要保原PCM，應提供原聲而不是同時提供來源 latent，並注意 40ms 時間格。尚未實跑完整音樂重繪模型，接縫仍必須聆聽。
- 場景和攝影機若已在 Blender，直接以 Z pass → 固定範圍 Map Range（近亮遠暗）輸出 Raw 深度圖，另保留 32-bit EXR，不必重新估深。兩個既有技術機位的數值已核對；LTX 仍需相容工作流與真實推理確認。
- 只有聲音需要退修時保留原畫，按來源 PTS 對齊新分軌，再串流複製原聲畫。FFmpeg 合成訊號實證 12 個影片封包、189 個原聲封包完全相同，新增 ALAC 分軌解碼後 48,000 個 PCM16 樣本一致；AAC 有約 22ms 封包起始差異，不能只看總片長便認定同步。指令及適用條件見上方，這不是完整觀影驗收。
- `ocr_review.sh` 只會寫進新的或空的資料夾，不會刪除任何檔案。若候選檔案同名（包含大小寫差異），以輸入順序的編號目錄保留每一組差異，不會互相覆蓋。
