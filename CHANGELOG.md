# 更新紀錄 / Changelog

## 2026-12-26：個人 AI 製片 CPU 工具包 v0.1.1（實驗版） / Personal AI Film CPU Kit v0.1.1 (experimental)
- 更正專案歸屬：這是宏達的個人製片工作流及整合工具，而非第三方 NOMI 官方軟體或官方代表。保留既有歷史、原授權聲明及上游致謝。
- Clarify attribution: the personal filmmaking workflow and integration tools of Hongda, not official third-party NOMI software or its representative. Existing history, license notice and upstream credits are retained.
- 本版包含下列已記錄的 CPU 檢查、可攜部署及恢復改進；各自實測範圍見技術說明，不代表已完成全片生成或新機部署。
- Includes the CPU checks, portability, and recovery improvements recorded below. See the technical notes for actual test scope; no complete film-generation or new-machine deployment is claimed.

## 2026-12-26：拒絕中途幾何改變造成的假相同 / Reject silently normalized frame geometry
- 影片中途改變解析度時，FFmpeg 的 framehash 輸出可能固定為第一格尺寸，讓不同畫面幾何得到相同雜湊。現在從同次解碼在輸出轉換前逐格核對幾何，若尺寸／像素長寬比不符或證據不完整即拒絕；原時間戳、雜湊、雙欄 helper 與 12 欄 TSV 不變。Antigravity 的 Ubuntu FFmpeg 6.1.1 與獨立 Linux FFmpeg 7.1.6 微型合成素材驗證，固定相同及未變更子區間通過，變尺寸、尺寸差異及 SAR 差異拒絕。這是保守技術檢查，不是完整影片藝術判斷。
- Mid-stream resolution changes can be silently normalized by framehash to the first output frame size. The geometry option now checks each decoded frame before output conversion in the same decode and rejects missing or mismatching geometry evidence. The existing timestamps, hashes, two-column helper and twelve-column TSV stay intact. Synthetic CPU fixtures on Antigravity Ubuntu FFmpeg 6.1.1 and independently on Linux FFmpeg 7.1.6 cover fixed matching frames, static subwindows, dynamic dimensions, size and SAR mismatches. This is a conservative technical check, not artistic acceptance.

## 2026-12-26：看圖批次接受 Linux 原生工具 / Let the VLM sweep use native Linux tools
- 沒有 `cygpath` 的 Linux 現在可用已安裝的原生 PowerShell 7 與 `llama-mtmd-cli`，直接使用 POSIX 路徑；寫任何輸出前先檢查執行檔與模型檔。Windows Git Bash 仍走 `cygpath`，轉換失敗會停止。WSL 裡的 Windows `.exe` 會被拒絕。只用合成短片、真 FFmpeg 與 PowerShell/cygpath/llama 替身檢查；未跑真 PowerShell、模型、WSL 或 Windows。
- Linux without `cygpath` can now use already installed native PowerShell 7 and `llama-mtmd-cli` with POSIX paths; executables and model files are checked before any output. Windows Git Bash still uses `cygpath`, and a failed translation now stops the run. Windows `.exe` tools inside WSL are refused. Checked with a synthetic clip, real FFmpeg and PowerShell/cygpath/llama mocks; no real PowerShell, model, WSL or Windows run.

## 2026-12-26：未修改畫面也要核對幾何 / Check frame geometry as well as pixel hashes
- 相同原始位元組和時間戳不代表畫面相同：平色畫格 32×16 與 16×32 的雜湊可以完全一樣；相同大小但不同像素長寬比也一樣。現在局部畫面比對同時核對 FFmpeg 回報的解碼尺寸與像素長寬比，既有時間戳、雜湊和 TSV 欄位不變。Linux FFmpeg 7.1.6 的三組平色合成素材實測：相同畫面通過，尺寸或像素長寬比不同均拒絕。不代表已完整感知畫面、色彩或聲音。
- Identical decoded bytes and timestamps need not mean the same picture. A flat 32×16 frame and a flat 16×32 frame can have the same hash, as can different sample aspect ratios at the same frame size. The optional retained-frame comparison now checks the decoded dimensions and sample aspect ratio reported by FFmpeg, without changing its existing timestamp, hash or TSV fields. Three small synthetic flat-color fixtures in Linux FFmpeg 7.1.6 passed the same-frame case and rejected both geometry mismatches. This does not establish complete visual, color or audio equivalence.


## 2026-12-26：只把已檢查的內容寫入同步目錄 / Write only the checked snapshot
- 接續前項修復：原檔若在掃描後改變，不能先把未檢查內容放進同步目錄的暫存檔，再靠雜湊攔住。現在直接用同一份已掃描、計算雜湊及核對實際大小的位元組寫入唯一暫存檔；保留原有衝突保護、讀回驗證及失敗清理。這是已讀快照，而非宣稱原檔從未變動。本機 Windows PowerShell 以合成臨時檔驗證；不代表另一台 Windows 電腦完整打包與還原已實測。
- Follow-up: a source could change after scanning, so writing it again into a synchronized folder before checking its hash was not safe. Only the same checked byte snapshot is now written to a unique, exclusively created temporary file, with its actual size checked; conflict handling, read-back verification and cleanup remain. This is a coherent snapshot, not a guarantee that the live source never changed. Tested using synthetic temporary files in native Windows PowerShell, not a complete transfer-and-restore on another PC.

## 2026-12-26：打包時檔案仍在寫入也不產生壞包 / Keep packages consistent while files are changing
- 打包工具原本分次讀取大小、內容與雜湊；檔案若同時被寫入，可能回報成功，還原時卻整包被拒。Claude 的修復先讓大小、內容與雜湊來自同一次讀取，後續比對複製結果，避免交付損壞的包。複製失敗（例如磁碟已滿）也不再留下固定名稱的 `.part` 擋住之後每次重試。Linux 原生 PowerShell 7.7.1 以臨時實檔重現並驗證（僅調整路徑分隔符號）；未做完整 Windows 打包與還原測試。
- The packager read size, content and hash separately, so a file being written during packing could give a successful run whose package the restore tool then refused. The Claude fix first used one read for all three and checked the copied result, preventing a corrupt package from being delivered. A failed copy, such as a full disk, no longer leaves a fixed-name `.part` file that blocks every retry. Reproduced and tested with real temporary files in PowerShell 7.7.1 on Linux, with only path separators adapted; no complete Windows pack-and-restore test was run.

## 2026-12-26：還原後核對檔案再續跑 / Verify restored files before resuming
- 換電腦後不再只靠第一個檔案存在就顯示續跑指令。還原包驗證失敗、打包衝突、缺少工具，或目標檔案遺失、雜湊不符時，先保留待處理狀態。已移動路徑的檔案比對轉換後的雜湊。Linux 上以原生 PowerShell 7.7.1 執行續跑判斷區段，使用臨時實檔驗證九種情況；未重驗完整 Windows 新機還原。
- The restore tool no longer prints the resume command just because the first file exists. It checks package validity and conflicts, missing tools, and restored file hashes (including remapped files). The resume decision was tested with real temporary files in PowerShell 7.7.1 on Linux; a full Windows restore on another PC remains untested.

## 2026-12-26：保留未改鏡頭，先確認必要依賴 / Verify retained frames and check native dependencies
- 可選來源區間表讓鏡頭檢查比較解碼像素 SHA-256 及相對指定起點的逐格時間戳。原生 FFmpeg 合成反例證明錯誤 H.264 參數組即使解碼成功仍會變色；相同像素但起點偏移也能檢出。原本的抽格檢查不受影響。
- 看圖批次在寫任何輸出前檢查實際 FFmpeg、ffprobe、PowerShell 與 Python 入口；缺件先停止，補齊後可沿用原本空目錄。Linux 原生 FFmpeg 與 PowerShell/cygpath 替身驗過；不聲稱已重驗 Windows 真 VLM。
- Optional retained-region checks compare decoded-frame hashes and relative presentation timestamps; they catch silent picture changes and timing shifts. Tested with synthetic signals, not an artistic film review. The VLM sweep now checks native executable entry points before creating evidence, so missing dependencies no longer leave partial runs. Real Windows VLM inference was not re-tested.

## 2026-12-26：保留原生看圖失敗診斷 / Preserve native VLM failure diagnostics
- 看圖程式失敗時，原生 stderr 不再遺失，原樣留在當輪本機 JSON 紀錄，不混入模型回答。成功回覆格式不變。Linux 使用真 PowerShell 7.7.1 和可控替身實測原生錯誤碼 17、整批 rc2；正常仍 rc0。
- A failed native VLM call now retains stderr separately from the model answer in the local receipt. Successful JSON is unchanged. Tested with real PowerShell and a deterministic stand-in, including the existing FFmpeg sweep. Windows model inference remains unverified; raw error logs may contain local paths and should remain private.

## 2026-12-26：重試保留上一輪鏡頭證據 / Keep previous clip evidence on retry
- 鏡頭檢查重試時不再覆蓋既有表格或混用新舊畫格。輸出須為新或空目錄；若中途失敗，保留當次已取得的證據。修前實測可截斷上一輪表格；修後拒絕覆蓋，原檔雜湊不變。
- Clip QA now requires a new or empty output directory. A failed second clip leaves only evidence from that run, not stale strips from another run. Tested on Linux with existing technical clips, including an interrupted retry and two concurrent calls.

## 2026-12-26：每個抽格獨立保存證據 / One evidence record per requested frame
- 看圖工具若一格重複輸出兩份 JSON、另一格沒有輸出，原本可能剛好湊出預期總筆數而誤報正常。無效回覆現在各自保留一筆明確失敗紀錄與實際來源 PTS。以替身重現修前 rc0、修後 rc2；正常兩格仍 rc0。未驗證真實 Windows 模型。
- Invalid delegate output now yields one failed evidence record per requested frame, rather than allowing extra lines from one frame to hide a missing response from another. Source identity and finite timestamps are required. Reproduced with a shell stand-in; real Windows model inference remains unverified.

## 2026-12-26：不把解碼錯誤當成正常鏡頭 / Do not treat decode errors as clean clips
- FFmpeg 預設可能在部分影格解碼失敗後仍以成功狀態結束。鏡頭跳切及局部抽格入口改用原生 `-xerror`，保留錯誤與退出碼，避免將不完整畫面當成正常證據。
- FFmpeg can finish with a successful exit even after a decoding error. The cut detector and sampled-frame extraction now use native `-xerror` and preserve the original diagnostic and exit status. An incomplete visual check is not artistic rejection or full playback verification.

## 2026-12-26：保留好鏡頭再局修聲音 / Keep good pictures when fixing sound
- 整併實際驗證的原生無重編聲畫接回、取樣時間與透明層結束處理經驗；獨立合成訊號的證據與正式製片驗收分開。
- Added practical notes for preserving original streams, aligning a new lossless sound stem, and handling overlay EOF. The evidence comes from small synthetic exercises, not a finished-film review.

- 新增 Blender 原生 Z pass 至近亮遠暗深度圖的實測資料接縫；不宣稱已驗證 LTX 推理。
- Added the tested native Blender depth-guide export, without claiming LTX inference has been verified.

- 原生 C++ WAV32 讀寫數值核對，屬局修素材保存實證，不代表整套音樂模型已部署。
- Verified upstream C++ WAV32 IO on numeric samples, not the full music inference engine.

- GitHub 審查提醒 Bash 3.x 尚不支援大小寫轉換語法，改為暫時啟用原生 nocasematch 並復原，避免首次呼叫即失敗。以 Bash 5.2 相容模式與真 Git 驗證，未宣稱 macOS／Bash 3.2 實測。
- Removed Bash 4-only case conversion after review. Basename matching temporarily uses nocasematch and restores the prior setting. Tested with Bash 5.2 compatibility mode and real Git, not an actual Bash 3.2 installation.

## 2026-12-26：來源時間定位與完整差異 / Source-frame timing and reliable diffs
- 鏡頭檢查與看圖共用原生影片 PTS 取樣，避免較長音軌、前置延遲、變動影格率或未知片長造成取錯畫格。紀錄實際解出的來源時間與所請時間，不混同模型推理耗時。雲端 Linux 使用極小技術測試訊號驗證；Windows 真實看圖模型仍待本機驗證。
- Both frame checks sample actual video packet PTS and record the decoded frame's source PTS, not inference duration. Tested on Linux with minimal technical signals; Windows VLM inference remains unverified for this change.
- 程式審閱同名檔案依輸入序號區隔，避免覆蓋前一個差異；一般檔名行為不變。
- Incremental review keeps colliding basenames in separate ordered directories instead of silently losing a diff. Non-colliding names stay unchanged.
- Blender 特效入口在渲染前拒絕無效影格或種子參數，並使用原生 Python 錯誤退出碼，避免未生成畫面卻回報成功。
- Blender FX rejects invalid frame/seed arguments before rendering and uses the native Python error exit code; the failure was reproduced and corrected with Blender 4.3.2.

## 2026-12-26：更可靠的續跑與聲音收尾 / Safer retries and sound tails
- 程式審閱缺 Git 或 OCR 時，先提示缺少的依賴，不建立半成品資料夾。看圖遇到缺格、模型失敗或不完整回答時，回報未完成且不覆蓋先前證據。八音盒單次版本不再從第二次演奏裁取尾音。
- The review script checks Git and OCR before writing output. The frame sweep reports missing frames, failed inference and incomplete answers without replacing previous evidence. The once-only music-box stem renders its own tail rather than cutting into the second pass.
- Linux 僅驗證 OCR 缺依賴時可安全重試、看圖 shell 流程以替身驗證錯誤回報，以及八音盒合成脈衝尾音；不代表完整 Windows 部署、真模型看圖或完整聽音已驗收。
- Linux checks cover the missing-dependency retry, shell-level VLM error handling with stand-ins, and a synthetic audio pulse tail, not a full Windows deployment, actual model inference, or complete listening review.

## 2026-12-25：鏡頭檢查正確回報 / Reliable clip checks
- 在 Linux 實際執行範例，修正缺少 `column` 就中斷，以及連續跳切時時間欄位串在一起的問題。若 FFmpeg 場景偵測失敗，顯示錯誤並停止，不會當成沒有跳切。
- Ran the sample clip check on Linux. Fixed the missing-`column` exit, malformed first-cut time when multiple cuts occur, and scene-filter failures being reported as no cuts.

## 2026-12-25：續作時少跑一次對帳 / Less repeated work
- 分享實際製片的客戶端續作修正：新鏡頭不必重複查兩次，原有鎖與收據保留。也補充來源紀錄與檔案驗證的不同。
- Shared a small production-derived improvement that avoids duplicate reconciliation for new shots while retaining the output lock and receipt checks; clarified source evidence versus file integrity.

## 2026-12-24：介紹和指南重寫 / Friendlier docs
- 把介紹和指南改成先說能幫上什麼忙，再說怎麼用。規格、指令和量測數據移到 [TECHNICAL.md](TECHNICAL.md)。工具本身沒有改動。
- The introductions and guides now start with what the tools can help you with. Specs, commands and measurements moved to [TECHNICAL.md](TECHNICAL.md). The tools themselves did not change.
- 更正：本機看圖每段影片只抽兩張畫面，不會看完整段；Blender 特效輸出的是 PNG 圖片。技術說明也補上中文重點。
- Corrected: the local image check samples two frames per clip rather than the whole clip, and the Blender effects are written as PNG frames. The technical notes now include a Chinese summary.

## 2026-12-24：換電腦時少漏一點東西 / Moving to a new PC
- 新增 [`portable/`](portable/README.md)，幫你打包腳本、工作流和筆記，到新電腦先看缺什麼再還原。還沒有在另一台新電腦上部署過。
- Added [`portable/`](portable/README.md), which packs your scripts, workflows and notes, then shows what the new PC is missing before restoring them. Not yet deployed on a separate new PC.

## 2026-12-24：分享兩份製作經驗 / Two notes from our own work
- [ComfyUI 斷線後怎麼接回來](COMFYUI-RESUME.md)，以及[《最後一顆星》的製作過程](examples/last-star-production.md)。
- [Picking up a ComfyUI job after a disconnect](COMFYUI-RESUME.md), and [how The Last Star was made](examples/last-star-production.md) (in Traditional Chinese).

## 0.1.0（2026-12-23）：第一次公開，實驗版 / First public release, experimental
- 八音盒聲音、飄雪和光點特效、鏡頭檢查、本機看圖、程式審閱，以及做測試影片的小腳本。
- Music-box sound, snow and light effects, clip checks, local image checks, code review, and a small script that makes test clips.
