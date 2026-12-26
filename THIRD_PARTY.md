# The tools we rely on / 我們用到的工具

Our scripts are small because the projects below do the hard work. Thank you to everyone who builds and looks after them.

None of them are included in this repository. Please get each one from its official source and follow its own license.

我們的腳本能這麼小，是因為真正困難的部分，下面這些專案已經做好了。謝謝每一位開發和維護的人。這個倉庫沒有附上這些工具，請從官方來源取得，並遵守各自的授權。

| Used by | Component | License | Official source |
|---|---|---|---|
| clip_qa, vlm_sweep, compositing and muxing notes | FFmpeg / ffprobe | LGPL-2.1+ / GPL depending on build | https://ffmpeg.org |
| particle_fx, alpha-pass notes | Blender | GPL-3.0-or-later | https://www.blender.org |
| musicbox_synth | NumPy / SciPy | BSD-3-Clause | https://numpy.org, https://scipy.org |
| musicbox_synth | python-soundfile (libsndfile) | BSD-3-Clause (LGPL-2.1 libsndfile) | https://github.com/bastibe/python-soundfile |
| vlm_frame, vlm_sweep | llama.cpp (`llama-mtmd-cli`) | MIT | https://github.com/ggml-org/llama.cpp |
| vlm_frame, vlm_sweep | Qwen3-VL-4B-Instruct GGUF weights | Apache-2.0 | https://huggingface.co/Qwen/Qwen3-VL-4B-Instruct-GGUF |
| ocr_review | Open Code Review (`ocr`) | Apache-2.0 | https://github.com/alibaba/open-code-review |
| vlm_frame, portable | PowerShell 7 | MIT | https://github.com/PowerShell/PowerShell |
| portable (example config only) | ComfyUI | GPL-3.0 | https://github.com/Comfy-Org/ComfyUI |
| portable (optional tool) | Git | GPL-2.0 | https://git-scm.com |
| portable (suggested installer) | winget | MIT | https://github.com/microsoft/winget-cli |
| optional local director model (not required by this kit) | Basalt 0.11.0 | MIT | https://github.com/jesdga95/basalt |
| optional local director model | Qwen4-35B-A3B-Unbound v2.0 Basalt pack | Apache-2.0 + NOTICE | https://huggingface.co/nokeepai/Qwen4-35B-A3B-Unbound-Basalt |
| optional Basalt dependency installer | uv | MIT / Apache-2.0 | https://github.com/astral-sh/uv |

- The default melody in `musicbox_synth.py` is "Stille Nacht" by Franz Xaver Gruber (1818), which is in the public domain.
- `clip_qa.sh` follows the frame-checking practice that [hiwise/qm-muse-skill](https://github.com/hiwise/qm-muse-skill) kindly shared (MIT; the rea-video derivative is Apache-2.0). Its method also informed honest failure reporting in `vlm_sweep.sh`: missing or failed checks do not count as completed. No upstream code or media was copied.

- [Randy Thom, Designing A Movie For Sound](https://randythom.blog/2017/05/05/designing-a-movie-for-sound/): an artistic reference for treating sound as part of the storytelling. No text, recordings or implementation copied.
- [Lightricks, LTX Union Control](https://docs.ltx.io/open-source-model/feature-guides/structural-control/union-control/): reference for the depth-guide convention. The Blender data export was tested separately; no LTX weights or gated workflows are distributed here.
- [ServeurpersoCom/acestep.cpp](https://github.com/ServeurpersoCom/acestep.cpp) (MIT): upstream C++ audio IO was exercised directly; its native repaint and model engine are not included or claimed to be deployed in this kit. Thanks also to the ACE Studio and StepFun teams behind ACE-Step.
- Thanks to the automated GitHub code review for pointing out the Bash 3 compatibility issue; the fix uses Bash's native [conditional matching](https://www.gnu.org/software/bash/manual/html_node/Conditional-Constructs.html).

- Thanks to [FFmpeg's framehash and concat documentation](https://ffmpeg.org/ffmpeg-formats.html#framehash) for the native decoded-frame verification method, and to the reporter of [Kano #40](https://github.com/syncshio/kano/issues/40) for the reminder that fetching a package is not proof its runtime dependencies are available. No Kano code is included.
