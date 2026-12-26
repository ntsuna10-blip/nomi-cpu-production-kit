# Personal AI Film CPU Kit

[繁體中文](README.zh-TW.md) | [Technical notes](TECHNICAL.md) | [Picking up a ComfyUI job after a disconnect](COMFYUI-RESUME.md) | [Move to a new PC](portable/README.md)

**今天誰顧店 (Who's Minding the Shop?)** is my personal AI-native film studio. I make original short films about ordinary life meeting the impossible: characters with their own ideas, natural conversations, expressive movement, and pictures and sounds that tell a story together.

I set the creative direction, and ChatGPT acts as the AI lead director and production coordinator. I want the AI to explore and make artistic choices, not simply follow a fixed recipe. The aim is to make films worth watching; the technology is there to help, not to define the art.

This repository shares a small, independent collection of open-source CPU tools developed during that work. They help check generated footage, preserve useful parts during a repair, create simple effects and sounds, and recover interrupted jobs while the graphics card is busy. Start with the example below. You do not need the private studio system to use these tools.

The latest published release is v0.1.1, experimental. See the technical notes for what has been tested.

## The bigger workflow, and where this kit fits

A promising image, a performance or a sound can change a story for the better. We explore candidates, keep the good parts, and repair the specific problem rather than regenerate everything. Natural acting, smooth motion and a complete sound-on viewing experience matter more than a model's name or a score. The five creative capabilities — story, visual design, moving images, sound and editing — can work together in any useful order.

Local computers and cloud services complement each other. We use native tools and APIs where they fit, reuse compatible weights and intermediate results, keep models available for related batches, prepare the next task while the current one runs, and check actual results before retrying an interrupted job. Larger or higher-precision models are worth exploring when genuine artistic gains justify the resources. Cloud hardware and quota are not guaranteed.

These are the broader studio's working principles and ongoing development directions, not features all delivered by this repository. This kit neither includes the full production system nor distributes models, private footage, scripts or credentials. It is not an official NOMI product; NOMI is third-party software used independently in the broader workflow. The kit's measured results and limitations remain in the technical notes.

## What it can help with

| If this sounds familiar | Try this |
|---|---|
| You have a pile of new clips and want to find the bad ones quickly | `qa/clip_qa.sh` lists the video specs, flags possible scene changes in a one-shot clip for you to review, and lines up the first, middle and last frames for you. |
| You worry that a reference image, text or a watermark slipped into a shot | `qa/vlm_sweep.sh` takes two frames from each clip, one in the middle and one near the end, checks them on your own computer and flags the suspicious ones. It does not watch the whole clip, and your images are not sent anywhere. |
| You want a music box, or the sound of one winding down as the tune sinks with it | `audio/musicbox_synth.py` computes the sound directly, with no sample files. It also makes a bell and a wind-up key. |
| You want drifting snow, golden light, glitter or a ring of light | `fx/particle_fx.py` uses Blender to render transparent PNG frames (960×544, 24 per second) to lay over your footage. The command to turn them into a video file is in the [technical notes](TECHNICAL.md). |
| You changed scripts that are not in git and want your AI coding assistant to check them | `qa/ocr_review.sh` compares the old copy you kept with the new file, then gathers the differences and review rules for the assistant you already use. |
| ComfyUI disconnected halfway and you are not sure whether to resend | [This note](COMFYUI-RESUME.md) shows how to check first, so you are less likely to render or pay twice. |
| You are changing computers and worry about leaving scripts or workflows behind | [`portable/`](portable/README.md) packs those small files, tells you what the new PC is missing, then restores them. |

## Try one first

The clip check is the easiest place to start. With [FFmpeg](https://ffmpeg.org/) and Git Bash installed, run this in the repository folder:

```bash
bash examples/make_sample_clips.sh samples
bash qa/clip_qa.sh samples qa_out
```

If Git Bash cannot find `ffmpeg` or `ffprobe` on `PATH`, use these commands instead. Replace the example paths with your installed executables. The sample generator uses only `FF`. Clip QA and `qa/vlm_sweep.sh` accept both `FF` and `FP` for a single invocation.

```bash
FF='/c/Program Files/FFmpeg/bin/ffmpeg.exe' bash examples/make_sample_clips.sh samples
FF='/c/Program Files/FFmpeg/bin/ffmpeg.exe' FP='/c/Program Files/FFmpeg/bin/ffprobe.exe' bash qa/clip_qa.sh samples qa_out
```

The first line makes a few test clips. The second checks them and puts the results in `qa_out`. On retry, choose a new or empty output folder so earlier evidence is preserved. Once that makes sense, replace `samples` with your own folder of `.mp4` files. Commands, versions and measured speeds for the other tools are in the [technical notes](TECHNICAL.md).

## Good to know before you use it

- We have tested on one Windows 11 PC. The sample clip check also runs on Linux with FFmpeg 7.1.6, without needing `column`. Other Linux checks cover OCR dependencies and same-name file handling (with a delegate stand-in), a synthetic audio pulse tail, VLM shell error paths, Blender argument errors, and synthetic audio stream-copy checks, not full workflows; the image-checking tool has only run a real model on Windows. On Linux it now accepts native PowerShell 7 and llama.cpp, checked with stand-ins only. macOS and WSL remain untested.
- The image-checking AI makes mistakes, especially with small or distant things. Let it suggest which frames deserve a second look; the decision is yours.
- The tools do not need a graphics card, but they do use CPU and memory. Local image checking peaked at about 5.4 GB of RAM in our test.
- Please judge the synthesized sounds with your own ears.
- The moving tool has not yet been deployed on a separate new PC.
- This is an experimental project. We cannot promise regular maintenance or reply times.

## A film we made

[The Last Star](https://youtube.com/shorts/8C7kJkRnIMw) is a Christmas short. We also wrote down [how it was made](examples/last-star-production.md) (in Traditional Chinese): the tools, the clips we left out, and the recut we did after noticing that the story needed more time.

## How Does AI Make a Film? — season-one technical reading guide

Updated 2026-12-26. The series is planned, not released. These twelve topics point to existing public examples or original documentation; this is a reading guide, not a mandatory production pipeline or a claim that this CPU kit implements the entire studio.

| Topic | Where to start and what is established |
|---|---|
| 01 — AI lead direction and creative choices | **Public example:** [The Last Star production notes](examples/last-star-production.md). A concrete example of choosing and recutting material, not proof of full autonomy. |
| 02 — Working within 12 GB VRAM | **Design direction:** [Basalt configuration](https://github.com/jesdga95/basalt/blob/main/docs/configuration/index.md) and [Diffusers memory documentation](https://huggingface.co/docs/diffusers/optimization/memory). Quantization and offloading are alternatives with trade-offs, not GPU results from this kit. |
| 03 — Choosing models and precision by task | **Design direction:** [Diffusers quantization guide](https://huggingface.co/docs/diffusers/quantization/overview). Match quality, task, and actual hardware; a larger model is not automatically better. |
| 04 — Staged audiovisual generation and joint latent models | **Upstream direction:** [MiniMax H3](https://github.com/MiniMax-AI/MiniMax-H3) and [Tela CLI](https://github.com/sfumato-ai/tela/blob/main/docs/cli.md). Upstream stages and native options are version-specific; the CPU kit is not an H3 engine and has not verified this GPU pathway. |
| 05 — Rolling prefetch and moving fewer bytes | **Design direction:** [Hugging Face Hub cache](https://huggingface.co/docs/huggingface_hub/en/guides/manage-cache) and [Diffusers memory guidance](https://huggingface.co/docs/diffusers/optimization/memory). Reuse valid data, avoid unnecessary transfers; no measured end-to-end speedup claimed. |
| 06 — Local and cloud computing together | **Direction and resource limits:** [Google Colab resource FAQ](https://research.google.com/colaboratory/faq.html). Model API calls are distinct from independent VMs; compute units, accelerator availability, timeouts and network matter. No guaranteed cloud GPU. |
| 07 — Model residency and compatible batches | **Design direction:** [ComfyUI server routes](https://github.com/Comfy-Org/docs/blob/main/development/comfyui-server/comms_routes.mdx). Reuse compatible resident resources and native queue/history information; a multi-season or large-scale run is untested. |
| 08 — Local repair and retaining the untouched picture | **Reusable CPU tool:** [Technical notes, retained-frame checks](TECHNICAL.md#checking-a-retained-picture-after-a-cut-or-concatenation). Pixel hashes, PTS and decoded geometry are bounded technical evidence, not whole-film equivalence. |
| 09 — Spotting defects and fixing root causes | **Reusable CPU example:** [Changelog](CHANGELOG.md) and [clip QA limitations](TECHNICAL.md#known-limitations). Native FFmpeg decoding failures must not silently pass; the checks cannot judge an entire film. |
| 10 — Delegating models and tools | **Reusable CPU example:** [Technical notes](TECHNICAL.md#what-each-tool-does), including the local VLM sweep. Real inference was tested on Windows; Linux paths were checked with stand-ins only. No general-purpose agent orchestrator is distributed. |
| 11 — Native tools and recovering interrupted jobs | **Reusable notes and tools:** [ComfyUI recovery](COMFYUI-RESUME.md) and [portable package](portable/README.md). Check actual state before resubmitting; a full migration to another PC remains untested. |
| 12 — Sound, picture, and watching the whole film | **Public example and reusable CPU tools:** [The Last Star](examples/last-star-production.md) and [sound/retained-shot notes](TECHNICAL.md#keeping-a-finished-shot-while-fixing-its-sound-or-effects). Audio alignment checks and the music-box tool support creation; listening and watching a complete film still matter. |

## How you may use it

The code is under the MIT license. You may use, change and share it, including commercially, as long as you keep the license notice.

The license covers the code only. Films, screenplays, characters, artwork, music, footage, audio and third-party brands and software are **not** included. This independent personal integration is not the official NOMI software, its developer, or an official representative. NOMI is a third-party software name; the historical contributor wording in the license refers only to contributors to this repository, and does not assert ownership of that software or name. Other people's tools keep their own licenses, listed in [THIRD_PARTY.md](THIRD_PARTY.md).

## Thank you

These small tools exist because many people spent years building things and chose to share them:

- [FFmpeg](https://ffmpeg.org/), which we rely on to check and convert video.
- [Blender](https://www.blender.org/), which renders the snow, golden light and glitter.
- [NumPy](https://numpy.org/), [SciPy](https://scipy.org/) and [SoundFile](https://github.com/bastibe/python-soundfile), which let us build a music box in code.
- [llama.cpp](https://github.com/ggml-org/llama.cpp) and [Qwen3-VL](https://github.com/QwenLM/Qwen3-VL), which make it possible to check images locally without a graphics card.
- [Open Code Review](https://github.com/alibaba/open-code-review), where the code-review rules and process come from.
- [PowerShell](https://github.com/PowerShell/PowerShell), which runs our Windows scripts, and [ComfyUI](https://github.com/Comfy-Org/ComfyUI), whose queue and history make it possible to find a job again after a disconnect.
- [hiwise/qm-muse-skill](https://github.com/hiwise/qm-muse-skill), where we learned the good habit of looking at the first, middle and last frame of every shot.
- Franz Xaver Gruber, who composed *Stille Nacht* in 1818. That public-domain melody is the music box's default tune.

Thank you to every author, maintainer and contributor. That work is theirs. We only built a few small things we needed on top of it.

Personal film workflow and toolkit: Hongda (宏達), made in collaboration with AI.
