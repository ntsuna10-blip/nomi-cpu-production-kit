# Third-party components (not bundled)

This kit ships only its own scripts. Nothing below is redistributed; install each from its official source and follow its license.

| Used by | Component | License | Official source |
|---|---|---|---|
| clip_qa, vlm_sweep | FFmpeg / ffprobe | LGPL-2.1+ / GPL depending on build | https://ffmpeg.org |
| particle_fx | Blender | GPL-3.0-or-later | https://www.blender.org |
| musicbox_synth | NumPy / SciPy | BSD-3-Clause | https://numpy.org, https://scipy.org |
| musicbox_synth | python-soundfile (libsndfile) | BSD-3-Clause (LGPL-2.1 libsndfile) | https://github.com/bastibe/python-soundfile |
| vlm_frame, vlm_sweep | llama.cpp (`llama-mtmd-cli`) | MIT | https://github.com/ggml-org/llama.cpp |
| vlm_frame, vlm_sweep | Qwen3-VL-4B-Instruct GGUF weights | Apache-2.0 | https://huggingface.co/Qwen/Qwen3-VL-4B-Instruct-GGUF |
| ocr_review | Open Code Review (`ocr`) | Apache-2.0 | https://github.com/alibaba/open-code-review |
| vlm_frame | PowerShell 7 | MIT | https://github.com/PowerShell/PowerShell |

- The default melody in `musicbox_synth.py` is "Stille Nacht" by Franz Xaver Gruber (1818), which is in the public domain.
- `clip_qa.sh` follows the "check the first, middle and last frame of every shot" practice described in ai-video-replica (hiwise/qm-muse-skill, MIT). No code was copied from it.
