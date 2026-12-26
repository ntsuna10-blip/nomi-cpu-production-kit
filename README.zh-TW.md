# 個人 AI 製片 CPU 工具包

[English](README.md) | [技術說明](TECHNICAL.md) | [ComfyUI 斷線了怎麼接回來](COMFYUI-RESUME.md#繁體中文) | [搬到新電腦](portable/README.md#繁體中文)

**今天誰顧店**，一間由 AI 顧店的電影工作室。（Who's Minding the Shop?）

這間「店」是我的個人 AI 原生電影工作室。我最在意的是說好故事、讓人物有生命力、找出令人驚喜的聲畫表現，以及享受創作本身。我負責故事方向與重要藝術決策，ChatGPT 擔任 AI 總導演，依作品需要動態組織不同模型、生成專長及本機與雲端算力，自主進行製片工作。這是目前的創作理念與發展方向，不代表每個環節已經完全自主運作。

這個公開庫是工作室中可分享的一小部分。做 AI 短片時，顯示卡常常忙著算下一個鏡頭；等待的時候，還可以先檢查剛算好的片段、做一點聲音，或準備要疊上去的雪花和光點。希望這些 CPU 小工具也能替你省下一些重複檢查和重做的時間。

目前是 v0.1.1 實驗版，還有不少沒測過的地方，下面會老實寫清楚。

## 這套小工具在整體製片中的位置

我想發展的是一套個人 AI 原生自主電影製作體系，而不是再做一條固定流程，或取代剪輯軟體。ChatGPT 擔任總導演與製片統籌，理解故事、人物、表演、視聽語言與藝術意圖，依實際需求選擇模型、委派獨立工作、使用工具、判斷成果並修復真正的缺陷。通用推理模型、影音理解模型，以及專門生成圖像、影片、語音、音效與音樂的模型，各自提供不同能力。合適的地方直接使用原生 CLI 或 API；GUI、工作台仍然是方便人類操作與介入的可選介面。這是能力組織，不是固定製片順序。

我的本機是 RTX 5070（12GB 顯存）、Ryzen 7 7700、64GB RAM。本機適合處理私人素材、低延遲操作，資源允許時也能保留有復用價值的常駐模型，但硬體限制仍然存在。我也使用現有 ChatGPT／Codex、Claude、Gemini／Antigravity 訂閱與合法免費資源實際提供的不同雲端環境。API 是模型呼叫，不一定提供獨立電腦；雲端代理與 Notebook 的運算能力、配額、網路、儲存及生命週期也不相同。Colab 的高顯存 GPU 僅是有需要時的候選，不能保證取得，也不是本庫已實測的能力。

底層工程方向是依實際需求選擇運算階段與粒度：盡量復用相容的模型權重、中間成果，按原生能力適時駐留、預取與釋放資源，只重新處理真正受到變更影響的畫面、聲音或剪輯區段。成熟工具已有的能力優先使用，不另造管理平台。目的是讓更多智慧投入故事、人物與聲畫藝術，而不是宣稱已量測的加速或成本改善。

整套個人製片體系還有不對外公開的現役整合與探索項目。本庫只是其中獨立、可合法公開的 CPU 工具子集；已實測功能及限制以本文下方和技術說明為準。不包含完整導演、私人製片體系、GPU 生成流程、完整雲端代理整合、模型或私人素材。上述發展方向不代表均已落地或驗證，也不能用此版本證明 GPU 生成品質、完整影片藝術驗收、新電腦實際部署或端到端成本與速度提升。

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
