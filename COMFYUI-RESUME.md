# Recovering ComfyUI jobs after an interrupted client / ComfyUI 斷線續作

Contribution: **林宏達 · NOMI**, with AI assistance. This is a sanitized, production-derived client-side technique, not a claim of a bug in ComfyUI or a server-side idempotency guarantee.

We thank the [ComfyUI project and contributors](https://github.com/Comfy-Org/ComfyUI) for their native workflow execution, queue and history APIs. The [official server-route documentation](https://docs.comfy.org/development/comfyui-server/comms_routes) is the upstream reference. No upstream source, model, weights, film assets, private logs or credentials are distributed here. This note is shared under the repository's MIT license.

## Failure and practical fix

A network or client interruption can occur after the server accepted a prompt but before the client received its response. Treating that error as “nothing submitted” and immediately posting again can duplicate a render (or incur another Partner Node charge).

A small client-side change that we used in production:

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

## Evidence and limits

On Windows 11, the existing client passed 20 of 20 fault-injection cases using a stand-in server and terminated clients, without GPU work. A real ComfyUI submission was recovered under the same prompt ID after terminating the client, and two pre-existing media outputs were recovered with matching original hashes. The real submission preceded a later lock-cleanup change; the latter was covered by the stand-in tests only. We did **not** deliberately disconnect the physical network, establish a guarantee of server-side idempotency, or test every backend or version. This is delivery/recovery evidence, not artistic acceptance.

## 繁體中文摘要

最容易重工的情況是 ComfyUI 已接單、回應尚未抵達，客戶端便斷線。直接重送可能重算或再次扣點。NOMI 的實際修法是先持久化原生圖、任務 ID 與輸入雜湊，恢復時依收據、原生佇列、歷史及既有成品對帳；仍在執行就等待、已完成就回收，付費請求結果不明不重送。單一輸出寫入者與原子寫入保護收據。

既有替身故障注入 20/20 通過；另有真實同 ID 回收及兩份成品雜湊相符的證據。後續鎖檔清理修正僅有替身測試涵蓋，未主動斷網重演，不誇大為所有情況均保證不重算。

感謝 ComfyUI 原作者、開發者及社群的原生 API 與工作流能力。歡迎依實際需求復用或改善本方法，無須為此建立額外管理系統。
