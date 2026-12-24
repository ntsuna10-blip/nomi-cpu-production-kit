# Portable workspace package / 可攜工作區還原包

Move the *small* part of a local AI production workspace (scripts, workflows, notes, receipts) to another Windows PC, and find out honestly what is still missing. Models, media and credentials stay out of the package.

[English](#quick-start) | [繁體中文](#繁體中文)

| File | Runs on | What it does |
|---|---|---|
| `New-PortablePackage.ps1` | old PC, PowerShell 7 | Copies allowlisted text files one way into a package folder, with a SHA-256 manifest. Large assets are only indexed. |
| `Restore-PortablePackage.ps1` | new PC, Windows PowerShell 5.1 or 7 | Reports hardware, tools, models and missing paths. With `-Apply`, restores verified files into a new folder. |
| `portable.example.json` | – | Configuration template. All paths in it are examples. |

## Quick start

**Old PC**

1. Copy `portable.example.json` to `portable.json` *outside* this repository and edit it. `roots[0]` is the project; the other roots (for example the model store) are only referenced.
2. Look at the plan, then write:
   ```powershell
   pwsh -File New-PortablePackage.ps1 -Config C:\private\portable.json -Destination X:\my-package
   pwsh -File New-PortablePackage.ps1 -Config C:\private\portable.json -Destination X:\my-package -Apply
   ```
   Add `-HashAssets` if the asset index should carry SHA-256 values. This reads every indexed asset.
3. Back up models and assets separately, keeping file times: `robocopy <from> <to> /E /COPY:DAT /DCOPY:T /XJ`.

**New PC**, from inside the package folder

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File Restore-PortablePackage.ps1
powershell -NoProfile -ExecutionPolicy Bypass -File Restore-PortablePackage.ps1 -Root E:\Project -Map "models=E:\models" -Apply
```

Then follow the printed TODO list, copy your assets back without replacing restored files (`robocopy <backup> <root> /E /COPY:DAT /DCOPY:T /XJ /XC /XN /XO`), and run it again with `-Root E:\Project -Map "models=E:\models" -VerifyAssets`. The resume command is printed only when everything is in place. You run it yourself.

## Safety rules it follows

- Plan by default. Nothing is written without `-Apply`.
- One-way packaging. A package file that changed since the last run is a conflict and is not overwritten. Nothing is deleted.
- The whole package is verified before the first write. Files go to a staging folder, are read back, and the folder is then renamed.
- Refuses a target that has content, sits inside an existing installation, is a system folder, or passes through a link or junction.
- Old root paths are rewritten only in configured code and config types. Receipts and other history stay verbatim. Files whose hash is pinned by another script are never rewritten; the restore refuses instead.
- Jobs that were in flight are reported for collection on the old PC, never resubmitted. See also [COMFYUI-RESUME.md](../COMFYUI-RESUME.md).

## Limits

- Windows only. Run on one Windows 11 PC with small synthetic files. **Not yet deployed on a separate new PC.**
- The secret filter catches common token formats, not everything. Review the file list yourself. **A package and its state file contain your own paths and work: keep them private and do not commit them.**
- Models are compared by name and size. Assets without a recorded SHA-256 are compared by size and time only.
- Missing paths are found by scanning for literal paths; paths built at run time are not seen.
- New root paths must be ASCII letters, digits, `_` or `-`, because they are written into source code.
- Licences of tools and models are yours to check and accept. Nothing is downloaded or installed for you.

## 繁體中文

把本機 AI 製片工作區裡「小而必要」的部分（腳本、工作流、筆記、收據）搬到另一台 Windows 電腦，並如實列出還缺什麼。模型、影音素材和憑證都不進還原包。

**舊電腦（PowerShell 7）**

1. 把 `portable.example.json` 複製到本倉庫**以外**的位置，改成自己的 `portable.json`。`roots[0]` 是專案；其他根目錄（例如模型庫）只被引用。
2. 先看計畫，再加 `-Apply` 寫入（指令同上）。加 `-HashAssets` 會讀取每個素材並記錄 SHA-256。
3. 模型和素材另外備份，並保留檔案時間：`robocopy <來源> <備份> /E /COPY:DAT /DCOPY:T /XJ`。

**新電腦（內建的 Windows PowerShell 5.1 即可）**

1. 在還原包資料夾內執行 `Restore-PortablePackage.ps1`，先看硬體、工具、模型和缺少的路徑。
2. 用 `-Root`、`-Map "models=E:\models"` 指定位置，加 `-Apply` 還原到新資料夾。
3. 照列出的 TODO 補齊工具，用 `/XC /XN /XO` 把素材複製回來（不蓋已還原的檔），再以相同位置加 `-VerifyAssets` 核對。全部就緒才會顯示續作指令，由本人執行。

**原則**：預設只看計畫；單向打包、衝突不覆寫、不刪檔；整包核對通過才寫入；拒絕已有內容、現有安裝內、系統位置或連結路徑；收據保留原文；在途工作只提示回舊電腦收件，不重送。

**限制**：只支援 Windows；只在一台 Windows 11 電腦用小型合成檔跑過，**還沒有在另一台新電腦部署過**。機密過濾只認得常見格式，請自行檢查檔案清單。**還原包和狀態檔含有你自己的路徑與工作內容，請保持私有，不要提交到公開倉庫。**

## Credits / 致謝

Contribution: Hongda (宏達) · NOMI, with AI assistance; a generic rewrite of the recovery script we wrote for our own workspace. Thank you to the maintainers and contributors of [PowerShell](https://github.com/PowerShell/PowerShell), [Git](https://git-scm.com/), [winget](https://github.com/microsoft/winget-cli) and [ComfyUI](https://github.com/Comfy-Org/ComfyUI), whose work this relies on or refers to. No upstream code is included. MIT covers these scripts only.

感謝 PowerShell、Git、winget 與 ComfyUI 的維護者和貢獻者。本目錄沒有包含上游程式碼；MIT 只涵蓋這些腳本。
