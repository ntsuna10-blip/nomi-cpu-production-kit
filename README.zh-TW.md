# 個人 AI 製片 CPU 工具包

[English](README.md) | [技術說明](TECHNICAL.md) | [ComfyUI 斷線了怎麼接回來](COMFYUI-RESUME.md#繁體中文) | [搬到新電腦](portable/README.md#繁體中文)

**今天誰顧店（Who's Minding the Shop?）** 是我的個人 AI 原生電影工作室。我喜歡日常生活遇見不可能的事，讓人物有自己的想法、自然地交流，讓動作、畫面與聲音一起把故事說好。

我負責創作方向及重要藝術決策，由 ChatGPT 擔任 AI 總導演與製片統籌。我希望 AI 能像創作者一樣自由探索，而不只是照表操作。技術是為了讓電影更好看，不是藝術的限制。

這個公開庫分享製片過程中發展的獨立開源 CPU 小工具：檢查生成的影片、退修時保留已完成的畫面、製作簡單聲音與特效，以及接回中斷的工作。顯示卡忙著製作下一鏡時，也能用 CPU 處理這些工作。你不需要整套私人製片系統，就能從下方範例開始使用。

目前發布的版本為 v0.1.1 實驗版，已實測功能與限制請見技術說明。

## 這套小工具在整體製片中的位置

有時一張意外出色的畫面、一個自然的表演或一段聲音，就能讓故事變得更好。我們探索不同候選，保留真正優秀的結果，只修必要的缺陷。角色生命力、動態流暢度與完整有聲觀影，比模型名稱或分數更重要。故事、美術、動鏡、聲音與剪輯是可以互相啟發的能力，不是固定的線性流程。

本機與雲端互補：能直接使用成熟原生工具與 API 就使用；相容權重、條件及中間成果盡量復用，同一模型集中處理相容工作，生成期間準備下一批素材。中斷時依真實任務及成果決定是否需要重做。只有確實能提升藝術品質及有效產能，才投入更大的模型、更高精度或不同運算環境。雲端硬體供應與額度依實際狀態，不保證取得。

這些是整體工作室的創作方式與持續開發方向，並非本庫已全部實作的功能。本庫不提供完整製片系統、模型、私人劇本、影像素材或憑證。NOMI 是第三方軟體，本庫是獨立個人開源工具，並非 NOMI 官方產品。實際測試及限制以技術說明為準。

## 它可以幫你什麼

| 你可能遇到的狀況 | 可以試試 |
|---|---|
| 一次算好很多鏡頭，想快點找出有問題的 | `qa/clip_qa.sh` 會列出影片規格，標出一鏡到底的片段裡疑似換場的地方供你檢查，再把開頭、中間、結尾的畫面排在一起給你看。 |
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

## 《AI 是怎麼拍電影的？》首季技術索引

更新：2026-12-26。首季規劃中，影集尚未發布。以下十二個主題連到現有公開實例、工具或原作者文件，方便按需查讀，不是固定製片流程，也不代表 CPU 工具包已實作整套工作室。

| 主題 | 從哪裡開始、目前的證據界線 |
|---|---|
| 01｜AI 總導演與創作決策 | **公開實例：** [《最後一顆星》製作紀錄](examples/last-star-production.md)。實際選材、重剪的例子，不代表全程已自主。 |
| 02｜在 12GB 顯存內工作 | **發展方向：** [Basalt 原作者設定文件](https://github.com/jesdga95/basalt/blob/main/docs/configuration/index.md)、[Diffusers 記憶體最佳化](https://huggingface.co/docs/diffusers/optimization/memory)。量化與卸載各有取捨，不是本庫的 GPU 實測。 |
| 03｜按任務與品質選擇模型、精度 | **發展方向：** [Diffusers 量化指南](https://huggingface.co/docs/diffusers/quantization/overview)。依成果品質、任務及實際硬體選擇，不以模型越大越好。 |
| 04｜分階段 H3 與聲畫共同潛空間 | **上游發展方向：** [MiniMax H3 原作者](https://github.com/MiniMax-AI/MiniMax-H3)、[Tela 原生 CLI](https://github.com/sfumato-ai/tela/blob/main/docs/cli.md)。上游模組和原生參數須依版本使用；本庫不是 H3 引擎，此 GPU 路線未在本庫驗證。 |
| 05｜滾動預取與減少資料搬運 | **發展方向：** [Hugging Face Hub 快取](https://huggingface.co/docs/huggingface_hub/en/guides/manage-cache)、[Diffusers 記憶體指南](https://huggingface.co/docs/diffusers/optimization/memory)。復用相容資料、避免無效傳輸，尚無整體加速量測。 |
| 06｜本機與雲端協同 | **方向及資源限制：** [Google Colab 資源 FAQ](https://research.google.com/colaboratory/faq.html)。模型 API 與獨立 VM 不同，CU、硬體供應、時間限制及網路須按實際狀態判斷，不保證取得雲端 GPU。 |
| 07｜模型駐留與相容批次 | **發展方向：** [ComfyUI 原生伺服器 API](https://github.com/Comfy-Org/docs/blob/main/development/comfyui-server/comms_routes.mdx)。復用相容駐留資源及原生佇列、歷史狀態；跨數十集規模尚未實測。 |
| 08｜局部退修與保留未修改畫面 | **可復用 CPU 工具：** [保留畫格核對](TECHNICAL.md#checking-a-retained-picture-after-a-cut-or-concatenation)。原始像素雜湊、PTS、解碼幾何是有限技術證據，不代表全片一致。 |
| 09｜主動發現異常與根因修復 | **可復用 CPU 實例：** [更新紀錄](CHANGELOG.md)、[鏡頭檢查限制](TECHNICAL.md#known-limitations)。不要讓 FFmpeg 解碼失敗誤報成功；檢查不能代替全部觀影。 |
| 10｜模型與工具委派 | **可復用 CPU 實例：** [技術說明中的本機 VLM sweep](TECHNICAL.md#what-each-tool-does)。Windows 真模型已測，Linux 路徑只以替身測試；本庫不包含通用代理調度器。 |
| 11｜原生工具與中斷安全接續 | **可復用筆記與工具：** [ComfyUI 斷線續作](COMFYUI-RESUME.md#繁體中文)、[可攜工具](portable/README.md#繁體中文)。重送前先核對實際狀態；另一台新電腦完整搬遷尚未實測。 |
| 12｜聲畫融合與完整觀影 | **公開實例及可復用 CPU 工具：** [《最後一顆星》](examples/last-star-production.md)、[聲音與保留畫面說明](TECHNICAL.md#keeping-a-finished-shot-while-fixing-its-sound-or-effects)。音訊對齊與八音盒工具是創作輔助，仍需用耳朵與完整觀影判斷作品。 |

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
