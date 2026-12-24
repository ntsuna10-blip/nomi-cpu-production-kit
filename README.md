# NOMI CPU Production Kit (v0.1.0, Experimental)

[繁體中文](README.zh-TW.md) | [ComfyUI resume practice](COMFYUI-RESUME.md) | [Move to a new PC](portable/README.md)

**Creative lead: Hongda (宏達) · NOMI film production brand · built with AI collaboration.**
The MIT license covers this software only. NOMI films and their assets are **not** licensed under MIT (see the last section).

> **Published film:** [The Last Star (YouTube Shorts)](https://youtube.com/shorts/8C7kJkRnIMw) · [Actual production notes, settings and lessons (繁體中文)](examples/last-star-production.md). Thank you to the creator and open-source communities.

Small, CPU-only tools extracted from a real AI short-film production. They run beside a GPU render without touching the GPU:

| Tool | What it does |
|---|---|
| `audio/musicbox_synth.py` | Physically-motivated music-box synth (comb-tine modes, pin click, wooden body, governor flutter). Also renders a **varispeed "unwind"** (pitch and tempo sink together to a stop), a **spin-up**, a church-style **bell** and a **wind-up key ratchet**. No samples and no models. Default tune: *Stille Nacht* (public domain). |
| `fx/particle_fx.py` | Blender (Cycles, **CPU**) procedural RGBA passes, 24 fps, 960×544: `snow_swirl`, `gold_vortex`, `glitter_burst`, `light_ring`. Comp-ready ProRes 4444 via ffmpeg. |
| `qa/clip_qa.sh` | Per-clip QA: ffprobe spec, **ffmpeg `scdet` in-shot cut detection** (an extra cut inside a one-shot clip usually means a reference image leaked or the clip jumps), and first/middle/last frame strips. |
| `qa/vlm_frame.ps1`, `qa/vlm_sweep.sh` | Local frame understanding with the official **Qwen3-VL-4B GGUF + llama.cpp on CPU** (`-ngl 0`, `-c 4096`). Flags reference sheets and on-screen text or watermarks; add your own continuity question. Nothing leaves the machine. |
| `qa/ocr_review.sh` | Incremental **Open Code Review** in delegation mode (no extra API key) for files that are not under git. It builds a throwaway baseline/candidate repo and returns the diff plus rule groups for your coding agent to review. |
| `portable/` | **Workspace recovery package** (Windows): packs allowlisted scripts and workflows with a SHA-256 manifest, then plans and restores them on another PC. Models and media are indexed, never copied. See the [guide](portable/README.md). Not yet deployed on a separate new PC. |

## Quick start (tested on Windows 11 + Git Bash + PowerShell 7 only)
```bash
# music box (Python 3.10+, numpy scipy soundfile)
python audio/musicbox_synth.py out_audio
# particle pass (Blender 5.x)
blender -b --factory-startup -t 8 --python fx/particle_fx.py -- out_fx snow_swirl 120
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
| musicbox_synth, particle_fx, clip_qa, make_sample_clips, ocr_review | Windows 11 + Git Bash (bash scripts), Python 3.11, Blender 5.3 | Linux, macOS, WSL (plain bash/Python, likely portable but **untested**) |
| vlm_frame, vlm_sweep | Windows 11 + Git Bash + PowerShell 7 | Linux, macOS, WSL (`vlm_sweep.sh` needs `cygpath` and stops elsewhere) |

- Windows 11, Ryzen 7 7700, 64 GB RAM, RTX 5070 12 GB. The GPU is not used by any tool here.
- Git Bash 2.56, PowerShell 7, Python 3.11.18 (numpy 2.4.6, scipy 1.17.1, soundfile 0.14.0), FFmpeg n9.0.2, Blender 5.3, llama.cpp b13656 (CPU x64), open-code-review v1.15.1.
- Measured:
  - Qwen3-VL-4B Q4_K_M on CPU: about 11–14 s per frame, 5.4 GB peak RAM.
  - Particle pass: about 0.8 s per frame on 8 threads.
  - Music box: a few seconds per stem.

## Known limitations
- **Experimental**, provided as is. No maintenance commitment.
- VLM answers are screening hints, not a verdict. Small or distant subjects produce false flags; a human must review any FLAG. A model's text output is not "watching" the film.
- No listening test is implied for the synthesized audio. Judge it by ear.
- Without `-c 4096`, llama.cpp may size the KV cache to the model's training length and use 25–30 GB of RAM.
- `vlm_frame.ps1` and `vlm_sweep.sh` are **Windows-only** as tested (PowerShell 7 `ProcessStartInfo.ArgumentList`, `cygpath`, Windows model paths). Only the Qwen3-VL **4B** size was tested.
- `ocr_review.sh` only writes into a new or empty output directory and refuses roots, drive roots, `.`/`..` and any folder that contains its inputs. It never deletes anything.

## Scope of the license: software only
Creative lead: Hongda (宏達). NOMI is the film production brand; these tools were built with AI collaboration. The MIT license covers **only the source code in this repository**. It does **not** cover any NOMI film, screenplay, character, artwork, music, footage, audio, brand or other creative work, published or unpublished. None of those are included here. Third-party components keep their own licenses (see `THIRD_PARTY.md`).

## Acknowledgements
We gratefully acknowledge the creators, maintainers and contributors of [FFmpeg](https://ffmpeg.org/), [Blender](https://www.blender.org/), [NumPy](https://numpy.org/), [SciPy](https://scipy.org/), [SoundFile](https://github.com/bastibe/python-soundfile), [llama.cpp](https://github.com/ggml-org/llama.cpp), [Qwen3-VL](https://github.com/QwenLM/Qwen3-VL), [Open Code Review](https://github.com/alibaba/open-code-review), [PowerShell](https://github.com/PowerShell/PowerShell), and the shot-review approach shared in [hiwise/qm-muse-skill](https://github.com/hiwise/qm-muse-skill). We also acknowledge Franz Xaver Gruber's 1818 composition *Stille Nacht*, used as the public-domain example melody. See [THIRD_PARTY.md](THIRD_PARTY.md) for the component sources and licenses. NOMI builds on these contributions and does not claim authorship of them.
