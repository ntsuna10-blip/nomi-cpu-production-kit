# NOMI CPU 製片工具包（v0.1.0，Experimental 實驗性）

[English](README.md) | [ComfyUI 斷線續作](COMFYUI-RESUME.md) | [搬到新電腦](portable/README.md#繁體中文)

**創作主導者：宏達｜NOMI 製片品牌｜AI 協作。**
MIT 只授權本軟體，NOMI 電影與資產不在 MIT 授權範圍內（見文末）。

> **正式公開成片：** [《最後一顆星》 (YouTube Shorts)](https://youtube.com/shorts/8C7kJkRnIMw) · [實際製片工作流、參數與心得](examples/last-star-production.md)。感謝所有分享成果的創作者和開源社群。

這些工具從真實 AI 短片製片中抽出，全部只用 CPU，可以和 GPU 生成同時執行而不佔用 GPU：

| 工具 | 用途 |
|---|---|
| `audio/musicbox_synth.py` | 物理建模八音盒：梳齒模態、撥針、木盒共鳴、調速器顫動。另外輸出**發條鬆脫變速**（音高與速度一起下沉到停）、回魂加速、教堂鐘與上發條棘輪。不用取樣、不用模型；預設曲為公有領域的〈平安夜〉。 |
| `fx/particle_fx.py` | Blender Cycles（**CPU**）程序化 RGBA 特效層，24 fps、960×544：飄雪旋升、金光旋渦、亮粉迸散、光環外擴。 |
| `qa/clip_qa.sh` | 逐鏡驗貨：ffprobe 規格；**scdet 鏡內跳切偵測**（單鏡 clip 出現切點，多半是參考圖洩漏或跳切）；頭、中、尾三幀條帶。 |
| `qa/vlm_frame.ps1`、`qa/vlm_sweep.sh` | 本機看圖，用官方 **Qwen3-VL-4B GGUF 加 llama.cpp 在 CPU 上執行**。判定參考設定稿、畫面文字或浮水印，可自行加入連戲提問。資料不離開本機。 |
| `qa/ocr_review.sh` | 不在 git 裡的檔案也能做增量 **Open Code Review**。採 delegation 模式，不需要另一把 API 金鑰。 |
| `portable/` | **工作區還原包**（Windows）：把白名單內的腳本與工作流連同 SHA-256 清單打包，在另一台電腦先看計畫再還原。模型和影音只列索引、不複製。見[指南](portable/README.md#繁體中文)。還沒有在另一台新電腦部署過。 |

## 實測環境（2026-12-23）
| 工具 | 已驗證 | 未驗證 |
|---|---|---|
| musicbox_synth、particle_fx、clip_qa、make_sample_clips、ocr_review | Windows 11 加 Git Bash（bash 腳本）、Python 3.11、Blender 5.3 | Linux、macOS、WSL：純 bash／Python，應可移植，但**未實測** |
| vlm_frame、vlm_sweep | Windows 11 加 Git Bash 加 PowerShell 7 | Linux、macOS、WSL：`vlm_sweep.sh` 依賴 `cygpath`，在其他環境會停止並提示 |

- 本機看圖只測過 Qwen3-VL **4B**。
- `ocr_review.sh` 只寫入新建或空的輸出資料夾。它會拒絕根目錄、磁碟根、`.`／`..`，以及包含輸入檔的資料夾，而且永不刪除任何檔案。
- 快速開始指令與量測數據見英文版 README，指令完全相同。

## 授權範圍：只涵蓋軟體
創作主導者：宏達。NOMI 為電影製片品牌；本工具以 AI 協作完成。MIT 授權**只涵蓋本 repo 的原始碼**，**不涵蓋**任何 NOMI 電影、劇本、角色、美術、音樂、影像、聲音、品牌或其他創作，無論是否已公開。這些內容一律沒有包含在本 repo 中。第三方元件各自保留原授權，見 `THIRD_PARTY.md`。

## 致謝
感謝 [FFmpeg](https://ffmpeg.org/)、[Blender](https://www.blender.org/)、[NumPy](https://numpy.org/)、[SciPy](https://scipy.org/)、[SoundFile](https://github.com/bastibe/python-soundfile)、[llama.cpp](https://github.com/ggml-org/llama.cpp)、[Qwen3-VL](https://github.com/QwenLM/Qwen3-VL)、[Open Code Review](https://github.com/alibaba/open-code-review)、[PowerShell](https://github.com/PowerShell/PowerShell) 的原作者、維護者及貢獻者，也感謝 [hiwise/qm-muse-skill](https://github.com/hiwise/qm-muse-skill) 分享逐鏡檢查方法，以及 Franz Xaver Gruber 於 1818 年創作的公有領域旋律〈平安夜〉。各項來源與授權見 [THIRD_PARTY.md](THIRD_PARTY.md)。NOMI 尊重並承認上述成果，絕不將上游貢獻冒稱為自身原創。
