# Moving your AI workspace to a new PC / 把 AI 製片環境搬到新電腦

[English](#english) | [繁體中文](#繁體中文)

## English

When you change computers, the big model files are easy to remember. What gets lost is the small stuff: a script you fixed last week, the workflow that finally worked, the note saying which shot you had reached.

These two scripts pack those small files on the old PC. On the new one, they first tell you what is already there and what is missing, and only restore when you say so. Models, footage and login details are not packed, so please back up models and footage separately and sign in again yourself.

It has **not yet been deployed on a separate new PC**. So far it has only run on one Windows 11 PC with small made-up files. Keep your old PC as it is until you have checked the new one.

| File | Where you use it | What it does |
|---|---|---|
| `New-PortablePackage.ps1` | Old PC, with PowerShell 7 | Packs the text files you listed. Large files are only noted in an index. |
| `Restore-PortablePackage.ps1` | New PC, with the built-in Windows PowerShell 5.1 or 7 | Shows the hardware, tools, models and missing paths, then restores into a new folder when you add `-Apply`. |
| `portable.example.json` | – | A settings template. Every path in it is an example. |

### Quick start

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

### How it avoids damaging your work

- Plan by default. Nothing is written without `-Apply`.
- One-way packaging. A package file that changed since the last run is a conflict and is not overwritten. Nothing is deleted.
- The whole package is verified before the first write. Files go to a staging folder, are read back, and the folder is then renamed.
- Refuses a target that has content, sits inside an existing installation, is a system folder, or passes through a link or junction.
- Old root paths are rewritten only in configured code and config types. Receipts and other history stay verbatim. Files whose hash is pinned by another script are never rewritten; the restore refuses instead.
- Jobs that were in flight are reported for collection on the old PC, never resubmitted. See also [COMFYUI-RESUME.md](../COMFYUI-RESUME.md).

### Limits

- Windows only.
- The secret filter catches common token formats, not everything. Review the file list yourself. **A package and its state file contain your own paths and work: keep them private and do not commit them.**
- Models are compared by name and size. Assets without a recorded SHA-256 are compared by size and time only.
- Missing paths are found by scanning for literal paths; paths built at run time are not seen.
- New root paths must be ASCII letters, digits, `_` or `-`, because they are written into source code.
- Licences of tools and models are yours to check and accept. Nothing is downloaded or installed for you.

## 繁體中文

換電腦時，大模型通常不會忘記帶。真正容易漏掉的是那些小東西：上週才修好的腳本、好不容易調通的工作流，還有記著「做到哪一鏡」的筆記。

這兩支腳本會在舊電腦把這些小檔案打包好。到了新電腦，它會先告訴你已經有什麼、還缺什麼，等你同意才還原。模型、影音素材和登入資料都不會打包，所以模型和素材要另外備份，帳號也要自己重新登入。

它**還沒有真的在另一台新電腦上部署過**，目前只在一台 Windows 11 電腦上，用自製的小檔案跑過。確認新電腦一切正常之前，請先保留舊電腦原本的樣子。

### 在舊電腦打包（需要 PowerShell 7）

1. 把 `portable.example.json` 複製到這個倉庫**以外**的地方，改名為 `portable.json`，填上自己的路徑。`roots[0]` 是你的專案，其他位置（例如模型庫）只會記錄，不會複製。
2. 先看看它打算打包什麼：
   ```powershell
   pwsh -File New-PortablePackage.ps1 -Config C:\private\portable.json -Destination X:\my-package
   ```
   清單沒問題，再加上 `-Apply` 真正寫入：
   ```powershell
   pwsh -File New-PortablePackage.ps1 -Config C:\private\portable.json -Destination X:\my-package -Apply
   ```
   想連素材的 SHA-256（檔案指紋）一起記下來，可以加 `-HashAssets`。它會讀過每一個素材檔，檔案多時要等一陣子。
3. 模型和素材另外備份，並保留檔案時間：
   ```powershell
   robocopy <來源> <備份> /E /COPY:DAT /DCOPY:T /XJ
   ```

### 在新電腦還原

1. 打開還原包資料夾，先執行這行。它只會列出狀況，不會改動任何東西：
   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File Restore-PortablePackage.ps1
   ```
2. 決定要放哪裡，再還原到一個新資料夾：
   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File Restore-PortablePackage.ps1 -Root E:\Project -Map "models=E:\models" -Apply
   ```
3. 照畫面上的 TODO 補齊工具，再把素材複製回來。這個寫法不會蓋掉剛還原的檔案：
   ```powershell
   robocopy <備份> <專案> /E /COPY:DAT /DCOPY:T /XJ /XC /XN /XO
   ```
4. 最後檢查一次：
   ```powershell
   powershell -NoProfile -ExecutionPolicy Bypass -File Restore-PortablePackage.ps1 -Root E:\Project -Map "models=E:\models" -VerifyAssets
   ```
   東西都到齊，它才會顯示接著做的指令。要不要執行，由你決定。

### 它怎麼保護你的檔案

- 沒有加 `-Apply`，就只看不寫。
- 如果還原包裡的檔案被改過，它會停下來告訴你，不會直接蓋掉，也不會刪檔。
- 還原前會先檢查整包檔案；有一個對不上，就不會開始寫入。
- 只還原到新的或空的資料夾，不會碰已經在用的專案。
- 舊電腦上還沒算完的工作，它會提醒你回去收，不會替你重送。

### 使用前請留意

- 目前只支援 Windows。
- **還原包和狀態檔裡有你自己的路徑和工作內容，請留在私人的地方，不要放進公開倉庫。**
- 它會擋下常見格式的密碼和金鑰，但不可能全部認得。打包前，請自己看過一次檔案清單。
- 模型只比對檔名和大小；沒有記錄指紋的素材，只比對大小和時間。
- 程式執行時才組出來的路徑，它看不到，可能要自己補。
- 新位置的路徑請用英文字母、數字、`_` 或 `-`。
- 它不會替你下載或安裝工具。各工具和模型的授權，也請自己確認。

## 致謝 / Thank you

這份工具改寫自我們為自己的工作環境寫的還原腳本，拿掉私人的部分，整理成大家都能調整的版本。謝謝 [PowerShell](https://github.com/PowerShell/PowerShell)、[Git](https://git-scm.com/)、[winget](https://github.com/microsoft/winget-cli) 和 [ComfyUI](https://github.com/Comfy-Org/ComfyUI) 的作者、維護者與貢獻者，有他們的成果，才有東西可以搬、也才搬得動。這裡沒有放入他們的程式碼，MIT 授權只涵蓋這個資料夾裡的腳本和說明。

This is a general version of the recovery script we wrote for our own workspace, with the private parts removed. Thank you to the authors, maintainers and contributors of PowerShell, Git, winget and ComfyUI. Their work gives us something worth moving and the means to move it. None of their code is included here, and the MIT license covers only the scripts and guide in this folder.

宏達（Hongda）｜個人 AI 製片工作流，與 AI 協作完成 / personal AI filmmaking workflow, made in collaboration with AI.
