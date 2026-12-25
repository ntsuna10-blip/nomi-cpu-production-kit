# 更新紀錄 / Changelog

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
