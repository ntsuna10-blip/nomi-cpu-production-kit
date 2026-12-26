# Personal AI Film CPU Kit

[繁體中文](README.zh-TW.md) | [Technical notes](TECHNICAL.md) | [Picking up a ComfyUI job after a disconnect](COMFYUI-RESUME.md) | [Move to a new PC](portable/README.md)

**今天誰顧店 (Who's Minding the Shop?)** is a personal AI-native film studio: a little place where AI minds the shop.

I care most about telling good stories, making characters feel alive, finding surprising ways to put images and sound together, and enjoying the act of creation. I set the direction and make important artistic decisions; ChatGPT, as the AI lead director, coordinates autonomous production work and chooses among different models, creative specialties, and local or cloud computing resources as the work needs them. This is the creative idea and direction behind the studio, not a claim that every part of the process is already fully autonomous.

These small CPU tools are one shareable part of the studio. When the graphics card is busy with the next shot, there is still plenty to do: check clips that just finished, make a bit of sound, or prepare snow and light to lay over the picture. We hope they save you some repeated checking and redoing too.

This is v0.1.1, an experimental release. Plenty is still untested, and we say so below.

## The bigger workflow, and where this kit fits

My aim is to build a personal, AI-native way of making original films, not another fixed production pipeline or a replacement for a video editor. ChatGPT serves as the lead director and production coordinator: it works on story, characters, performances, visual language and sound, chooses tools, delegates independent tasks, responds to actual results, and decides what really needs repair. General-purpose reasoning models, audiovisual understanding models and dedicated image, video, speech, sound and music generators each contribute different capabilities. Native command-line tools and APIs connect work where they make sense; a graphical interface or workstation remains an optional, useful way for a human to interact with them. These are capabilities, not mandatory production stages.

I work with a local RTX 5070 (12 GB VRAM), Ryzen 7 7700 and 64 GB RAM. Local execution is valuable for private material, low-latency interaction and keeping a useful model resident when resources allow; it cannot remove hardware limits. I also use different cloud environments available through my existing ChatGPT/Codex, Claude and Gemini/Antigravity subscriptions or lawful free resources. An API offers model calls, not necessarily an independent computer. Cloud agent and notebook environments have different compute, quota, network, storage and lifetime constraints; higher-memory GPUs in Colab are an on-demand possibility, not guaranteed or demonstrated by this repository. Access and eligibility determine what can actually be used.

The engineering direction is to choose computation at the right scale: reuse compatible model weights and intermediate results, keep useful resources resident or prefetch where supported, release them when appropriate, and redo only affected portions of a shot, soundtrack or edit. Prefer mature native features over new infrastructure. This is intended to free more attention for storytelling, character performance and audiovisual artistry; it is not a measured speed or cost claim.

The broader working system includes private integrations and experiments that are not distributed here. The public CPU kit is a small, independent, legally shareable subset: its actual checks and limits are documented below and in the technical notes. It does not ship the director, the whole production system, GPU pipelines, complete cloud-agent integrations, models or private materials. Not every direction above has been implemented or validated, and this release does not establish GPU generation quality, artistic acceptance of a complete film, successful deployment on a new PC, or end-to-end cost or speed improvements.

## What it can help with

| If this sounds familiar | Try this |
|---|---|
| You have a pile of new clips and want to find the bad ones quickly | `qa/clip_qa.sh` lists the video specs, finds cuts that should not be there in a one-shot clip, and lines up the first, middle and last frames for you. |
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
