# Recovering ComfyUI jobs after an interrupted client / ComfyUI 斷線續作

[繁體中文](#繁體中文)

Sometimes the connection drops right after you press "generate". You cannot tell whether ComfyUI received the job. Send it again and you may render the same shot twice, or pay twice if it uses a paid node.

This is what we do in our own production: write down what we are about to send, then check what really happened before sending anything again. It is a habit on the client side. It does not fix a bug in ComfyUI, and it cannot guarantee that a job never runs twice.

## How we do it

For those writing their own client, these are the steps:

1. Before POST, atomically persist an intent record with a client-generated prompt ID, the precise native workflow, hashes of its inputs and the expected output. Keep a single writer per intended output.
2. At resume, first check the existing receipt and output. Then read the native queue before history; a running job may move from the former to the latter while you query. Look up the same prompt ID, or compare the exact intended native graph and input identity when appropriate. An in-flight job is not a new job.
3. If history shows completion but the output was not collected, collect and validate the existing file. Where supported, embedded workflow metadata can help reconcile an orphaned file; do not trust the filename alone.
4. If the result of a potentially charged submission is unknown, stop that submission for reconciliation rather than retrying automatically. A locally free submission can be retried only when it is safe and clearly not already running.
5. Record the actual output hash and receipt atomically before advancing. Other independent jobs may continue; no new scheduler is required.

Read-only diagnostics (example for a local default-port server):

```sh
curl -sS http://127.0.0.1:8188/queue
curl -sS http://127.0.0.1:8188/history/PROMPT_ID
```

Replace `PROMPT_ID` with the saved ID. These endpoints are observations, not proof that an absent job never ran. Do not use queue-clearing or interrupt endpoints to resolve an uncertain submission.

## What we tested, and what we did not

We tested on Windows 11:

- Against a stand-in server, with clients killed partway through, our client handled 20 of 20 interruption cases. No GPU work was involved.
- With a real ComfyUI, we killed the client after submitting and found the job again under the same prompt ID. We also recovered two outputs that had already finished, and their hashes matched the originals.

We have **not** pulled the network cable for real, tried every backend or version, or shown that the server itself prevents duplicates. A later change to lock cleanup was tested only against the stand-in server. These tests show that jobs can be found again; they say nothing about whether the picture is any good.


## A smaller recovery path (2026-12-25)

A new shot with no receipt used to go through reconciliation twice: before taking the output lock, and again after taking it. We now use a read-only shortcut only if an existing receipt is present and there is no pending journal entry. Otherwise we take the same output lock and reconcile once before considering submission.

The queue, history, input/output checks and single-writer protection stay in place. If the recorded graph or inputs differ from the new request, we leave the original output alone. We recovered a finished shot offline in about 0.009 seconds with its original SHA-256 unchanged. A new-output branch check also confirmed that it did not perform the unlocked reconciliation. We expect up to two fewer queue/history calls for a new shot; we have not measured a new render's total time yet. This is not a reason to remove the lock or automatically retry a paid job.

One more practical point about source records: a readable file and matching hash do not establish permission to publish it. Report an incomplete source record separately from a hash mismatch. An exactly reproduced crop of a verified original can establish a derivative record; a visually similar picture alone cannot establish its edit history.

## 繁體中文

有時候才按下生成，網路就斷了，根本不知道 ComfyUI 到底有沒有收到。這時直接重送，同一個鏡頭可能算兩次；如果用的是付費節點，還可能多扣一次點數。

我們自己的做法很簡單：**送出前先記下來，斷線後先查清楚，再決定要不要重送。**

1. 送出前，先存好這次的任務 ID、完整工作流、輸入檔的雜湊值（檔案指紋），以及成品要放在哪裡。
2. 重新連上後，先看有沒有紀錄和成品，再查 ComfyUI 的佇列，最後查歷史紀錄。
3. 還在算，就等它；已經算完，就把成品收回來並檢查。
4. 如果是付費工作，又查不出結果，就先停下來確認，不要自動重送。
5. 收到成品後，存好紀錄，再做下一個。

上面的英文段落有查詢指令和寫程式時要注意的細節。

**測過什麼：** 我們用模擬伺服器做了 20 種中斷情況，20 種都正確處理；也在真的 ComfyUI 上，中斷客戶端後用同一個 ID 找回工作，另外找回兩份原本就算好的成品，檔案指紋都相符。

**還沒測什麼：** 沒有真的拔網路線試過，也沒有測過每個版本和每種節點。後來有一處鎖定檔清理的修改，只在模擬環境測過。所以它能減少重算的機會，但不能保證永遠不會發生。


### 2026-12-25：少跑一次對帳
沒有收據的新鏡頭以前會在取輸出鎖前後各查一次。現在只有既有收據存在、沒有待續送日誌時才走唯讀捷徑；其他情況取得原本的輸出鎖，只完整對帳一次。佇列、歷史、原圖與輸出識別、單寫入者保護皆保留。真實舊鏡離線回收約 0.009 秒，SHA-256 不變；預期每個新鏡少兩次查詢，尚未量測實際新生成總時間。
另外，檔案可讀、雜湊相符，不等於來源權利已完整。缺來源須另外回報；從已確認母圖精確重建裁切才有真實的衍生證據，不能只看畫面相似就猜造編修紀錄。

## 致謝 / Thank you

謝謝 [ComfyUI](https://github.com/Comfy-Org/ComfyUI) 的原作者、開發者和社群。佇列、歷史紀錄和工作流這些功能本來就在 ComfyUI 裡，我們只是學著好好使用。想了解上面那些查詢接口，可以看[官方的伺服器路由文件](https://docs.comfy.org/development/comfyui-server/comms_routes)。如果這個方法對你有用，歡迎拿去改成適合自己的樣子。

Thank you to the creators, developers and community of ComfyUI. The queue, history and workflow features were already there; we just learned to use them with care. The [official server-route documentation](https://docs.comfy.org/development/comfyui-server/comms_routes) is the reference for the endpoints above. No ComfyUI code, models or film assets are included. This note is shared under the repository's MIT license.

林宏達｜個人 AI 製片工作流，與 AI 協作完成 / personal AI filmmaking workflow, made in collaboration with AI.
