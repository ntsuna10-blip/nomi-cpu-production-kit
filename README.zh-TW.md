# 個人 AI 製片 CPU 工具包

[English](README.md) | [技術說明](TECHNICAL.md) | [ComfyUI 斷線了怎麼接回來](COMFYUI-RESUME.md#繁體中文) | [搬到新電腦](portable/README.md#繁體中文)

做 AI 短片時，顯示卡常常忙著算下一個鏡頭。等待的時候，其實還有很多事能先做：檢查剛算好的片段、做一點聲音、準備要疊上去的雪花和光點。

這裡整理了宏達在個人 AI 短片工作流中留下來的小工具。它們只用 CPU，不會去搶顯示卡。希望也能替你省下一些重複檢查和重做的時間。

目前是 v0.1.1 實驗版，還有不少沒測過的地方，下面會老實寫清楚。

## 它可以幫你什麼

| 你可能遇到的狀況 | 可以試試 |
|---|---|
| 一次算好很多鏡頭，想快點找出有問題的 | `qa/clip_qa.sh` 會列出影片規格，找出一鏡到底的片段裡不該出現的跳切，再把開頭、中間、結尾的畫面排在一起給你看。 |
| 擔心畫面混進參考圖、文字或浮水印 | `qa/vlm_sweep.sh` 在你自己的電腦上，從每段影片抽出中間和接近結尾的兩張畫面檢查，標出可疑的。它不會看完整段影片，圖片也不會傳出去。 |
| 想要八音盒的聲音，或發條慢慢鬆掉、音樂跟著沉下去的感覺 | `audio/musicbox_synth.py` 直接算出聲音，不需要取樣音檔。還能做鐘聲和上發條的聲音。 |
| 想在畫面上加飄雪、金光、亮粉或光環 | `fx/particle_fx.py` 用 Blender 算出一張張透明背景的 PNG（960×544，每秒 24 張），再疊到影片上。轉成影片檔的指令在[技術說明](TECHNICAL.md)。 |
| 改了沒放進 git 的腳本，想請 AI 程式助手幫忙看 | `qa/ocr_review.sh` 拿你留著的舊檔和新檔比對，把差異和檢查規則整理好，交給你平常用的助手。 |
| ComfyUI 算到一半斷線，不確定該不該重送 | [這篇筆記](COMFYUI-RESUME.md#繁體中文)說明怎麼先查清楚，減少重算或重複扣點。 |
| 要換電腦，怕漏掉腳本和工作流 | [`portable/`](portable/README.md#繁體中文) 幫你打包這些小檔案，到新電腦先告訴你還缺什麼，再還原。 |

## 先試一個

最簡單的是鏡頭檢查。裝好 [FFmpeg](https://ffmpeg.org/) 和 Git Bash 之後，在這個資料夾執行：

```bash
bash examples/make_sample_clips.sh samples
bash qa/clip_qa.sh samples qa_out
```

第一行會做出幾段測試影片，第二行檢查它們，結果放在 `qa_out`。重跑時請另選新或空的輸出資料夾，保留上一輪證據。看懂之後，把 `samples` 換成你自己放 `.mp4` 的資料夾就可以了。其他工具的指令、版本和實測速度都在[技術說明](TECHNICAL.md)。

## 使用前請先知道

- 我們在一台 Windows 11 電腦上測過；Linux 搭配 FFmpeg 7.1.6 也實測了範例鏡頭檢查，不必額外安裝 `column`。其他 Linux 檢查涵蓋 OCR 缺依賴與同名檔案處理（使用審閱替身）、合成脈衝尾音、看圖 shell 錯誤回報、Blender 無效參數退出，以及合成訊號的聲畫保留，不代表完整流程。看圖工具只在 Windows 跑過真模型；Linux 現在可用原生 PowerShell 7 與 llama.cpp，但只用替身檢查過。macOS 和 WSL 尚未驗證。
- 看圖的 AI 會看錯，太小或太遠的東西尤其容易誤報。它適合幫你挑出要多看一眼的畫面，好不好還是要由你決定。
- 不用顯示卡，但還是會用到 CPU 和記憶體。本機看圖實測最多用掉約 5.4 GB 記憶體。
- 合成的聲音好不好聽，請用自己的耳朵判斷。
- 搬家工具還沒有真的在另一台新電腦上部署過。
- 這是有空就整理的實驗專案，沒辦法承諾固定維護或回覆時間。

## 我們做的片

[《最後一顆星》](https://youtube.com/shorts/8C7kJkRnIMw)是一支聖誕短片。我們把[製作過程](examples/last-star-production.md)也寫了下來，包括用了哪些工具、哪些片段沒有用上，還有剪完才發現故事需要多一點時間的那次重剪。

## 可以怎麼使用

這裡的程式採用 MIT 授權，可以自由使用、修改和分享，也可以商用，請保留授權聲明。

授權只包含程式。電影、劇本、角色、美術、音樂、影像、聲音，以及第三方品牌、軟體均不包含。本專案是個人 AI 製片整合工具，不是 NOMI 官方軟體、開發者或官方代表。NOMI 是第三方軟體名稱；LICENSE 歷史上的 contributor 字樣僅指本倉庫程式的貢獻者，不主張第三方軟體或名稱的權利。其他人的工具各有自己的授權，整理在 [THIRD_PARTY.md](THIRD_PARTY.md)。

## 謝謝這些人

這些小工具能做出來，靠的是很多人長年累積並願意分享的成果：

- [FFmpeg](https://ffmpeg.org/)：檢查和轉換影片都靠它。
- [Blender](https://www.blender.org/)：雪花、金光和亮粉都是用它算出來的。
- [NumPy](https://numpy.org/)、[SciPy](https://scipy.org/)、[SoundFile](https://github.com/bastibe/python-soundfile)：讓我們能用程式做出八音盒的聲音。
- [llama.cpp](https://github.com/ggml-org/llama.cpp) 和 [Qwen3-VL](https://github.com/QwenLM/Qwen3-VL)：讓一般電腦不靠顯示卡也能在本機看圖。
- [Open Code Review](https://github.com/alibaba/open-code-review)：程式檢查的規則和流程來自它。
- [PowerShell](https://github.com/PowerShell/PowerShell) 和 [ComfyUI](https://github.com/Comfy-Org/ComfyUI)：前者執行 Windows 上的腳本，後者的佇列和歷史紀錄讓斷線後的工作有機會找回來。
- [hiwise/qm-muse-skill](https://github.com/hiwise/qm-muse-skill)：每個鏡頭都看頭、中、尾三張畫面，這個好習慣是從這裡學來的。
- Franz Xaver Gruber：1818 年寫下〈平安夜〉，八音盒的預設曲就是這段公有領域的旋律。

謝謝每一位作者、維護者和貢獻者。這些成果屬於他們，我們只是站在上面，做了幾個自己需要的小工具。

個人製片工作流與工具：宏達，與 AI 協作完成。
