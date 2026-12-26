#Requires -Version 7.0
# PowerShell 7 with a native llama.cpp build for the same OS (real inference tested on Windows only). Local, CPU-only visual QA of one frame with official Qwen3-VL GGUF via llama.cpp llama-mtmd-cli (no network, no GPU).
# usage: pwsh vlm_frame.ps1 -Image <png> -Prompt <text> [-Size 4B (tested; 2B|8B untested)] [-Threads 8]
param([Parameter(Mandatory)][string]$Image,[Parameter(Mandatory)][string]$Prompt,[ValidateSet('2B','4B','8B')][string]$Size='4B',[int]$Threads=8,[int]$MaxTokens=160)
$ErrorActionPreference='Stop'
$exe= if($env:LLAMA_MTMD_CLI){$env:LLAMA_MTMD_CLI}else{'llama-mtmd-cli'}
$m= if($env:QWEN3VL_DIR){$env:QWEN3VL_DIR}else{throw 'Set QWEN3VL_DIR to the folder holding the official Qwen3-VL-4B-Instruct GGUF + mmproj'}
$psi=[Diagnostics.ProcessStartInfo]::new($exe)
foreach($a in @('-m',(Join-Path $m "Qwen3VL-$Size-Instruct-Q4_K_M.gguf"),'--mmproj',(Join-Path $m "mmproj-Qwen3VL-$Size-Instruct-Q8_0.gguf"),'--image',$Image,'-p',$Prompt,'-t',"$Threads",'--temp','0','-n',"$MaxTokens",'-ngl','0','--no-warmup','-c','4096')){ [void]$psi.ArgumentList.Add($a) }
$psi.RedirectStandardOutput=$true; $psi.RedirectStandardError=$true; $psi.UseShellExecute=$false
$sw=[Diagnostics.Stopwatch]::StartNew(); $p=[Diagnostics.Process]::Start($psi)
$errTask=$p.StandardError.ReadToEndAsync(); $outTask=$p.StandardOutput.ReadToEndAsync(); $peak=0
while(!$p.HasExited){ try{$p.Refresh(); if($p.PeakWorkingSet64 -gt $peak){$peak=$p.PeakWorkingSet64}}catch{}; Start-Sleep -Milliseconds 200 }
$sw.Stop()
$receipt=[ordered]@{image=(Split-Path $Image -Leaf);seconds=[math]::Round($sw.Elapsed.TotalSeconds,1);peakRAM_MB=[math]::Round($peak/1MB);exit=$p.ExitCode;answer=$outTask.Result.Trim()}
# Keep diagnostics in the local failure receipt, separate from the model answer.
if($p.ExitCode -ne 0){$receipt.stderr=$errTask.Result}
[pscustomobject]$receipt | ConvertTo-Json -Compress
