<#
Restores a package made by New-PortablePackage.ps1. Works in Windows PowerShell 5.1 and PowerShell 7.
  plan (default, read-only):  powershell -NoProfile -ExecutionPolicy Bypass -File Restore-PortablePackage.ps1
  restore into a NEW folder:  add -Apply
  choose locations:           -Root E:\Project -Map "models=E:\models" -BackupRoot F:\backup
  check copied-back assets:   -Root E:\Project -VerifyAssets
It never downloads, installs, signs in, starts a model or submits a job, and it refuses a folder that already has content.
#>
[CmdletBinding()]
param([string]$Root,[string[]]$Map,[string]$BackupRoot,[switch]$VerifyAssets,[switch]$Apply)
$ErrorActionPreference='Stop'
[Console]::OutputEncoding=[Text.Encoding]::UTF8
function Say($t){Write-Output $t}
function HashBytes($b){$h=[Security.Cryptography.SHA256]::Create();try{([BitConverter]::ToString($h.ComputeHash($b))).Replace('-','').ToLowerInvariant()}finally{$h.Dispose()}}
function Utc($v){if($v -is [datetime]){$v.ToUniversalTime()}else{[DateTimeOffset]::Parse($v,[Globalization.CultureInfo]::InvariantCulture).UtcDateTime}}
function GB($n){[string]::Format([Globalization.CultureInfo]::InvariantCulture,'{0:N1} GB',$n/1GB)}
function List($v){@($v|Where-Object {$null -ne $_})}
$manifestPath=Join-Path $PSScriptRoot 'manifest.json'
if(!(Test-Path -LiteralPath $manifestPath -PathType Leaf)){throw 'manifest.json not found. Run this script from inside the package folder.'}
$mb=[IO.File]::ReadAllBytes($manifestPath);$m=[Text.Encoding]::UTF8.GetString($mb).TrimStart([char]0xFEFF)|ConvertFrom-Json
if($m.format -cne 'portable-package/1'){throw "Unknown package format: $($m.format)"}
$block=New-Object Collections.Generic.List[string];$steps=New-Object Collections.Generic.List[string]

# 1. This computer (read-only queries)
Say "MODE  $(if($Apply){'APPLY'}else{'PLAN (read-only)'})"
$os=Get-CimInstance Win32_OperatingSystem;$cpu=Get-CimInstance Win32_Processor|Select-Object -First 1
Say "OS    $($os.Caption) $($os.Version)";Say "CPU   $($cpu.Name.Trim()), $($cpu.NumberOfCores) cores";Say "RAM   $(GB ($os.TotalVisibleMemorySize*1KB))"
$smi=Get-Command nvidia-smi -CommandType Application -ErrorAction SilentlyContinue|Select-Object -First 1
if($smi){Say "GPU   $((& $smi.Source --query-gpu=name,memory.total,driver_version --format=csv,noheader) -join '; ')"}else{Say "GPU   $((Get-CimInstance Win32_VideoController|ForEach-Object {$_.Name}) -join '; ') (no nvidia-smi)"}
# Cloud-drive clients can present a virtual disk as a fixed one; it must not become the restore target or the backup.
$cloud=if($PSScriptRoot -match '^[A-Za-z]:' -and $Matches[0] -ne $env:SystemDrive){$Matches[0]}
$disks=@(Get-CimInstance Win32_LogicalDisk|Where-Object {$_.DriveType -eq 3 -and $_.Size -and $_.VolumeName -notmatch 'Google Drive' -and $_.DeviceID -ne $cloud}|Sort-Object FreeSpace -Descending)
if(!$disks.Count){throw 'No local fixed disk is available as a restore target.'}
Say "DISK  $(($disks|ForEach-Object {"$($_.DeviceID) $(GB $_.FreeSpace) free"}) -join '; ')"
# Registry only: calling wsl.exe where WSL is missing can open an install prompt.
$wsl=@(Get-ChildItem 'HKCU:\Software\Microsoft\Windows\CurrentVersion\Lxss' -ErrorAction SilentlyContinue|Where-Object {$_.GetValue('DistributionName')}|ForEach-Object {"$($_.GetValue('DistributionName')) (WSL$($_.GetValue('Version')))"})
Say "WSL   $(if($wsl){$wsl -join '; '}else{'no distribution registered'})"
foreach($t in List $m.tools){
 $x=Get-Command $t.id -CommandType Application -ErrorAction SilentlyContinue|Select-Object -First 1
 if($x){Say "TOOL  found    $($t.name)"}else{Say "TOOL  missing  $($t.name)";$steps.Add("$($t.name): $($t.install)")}
}

# 2. Locations. The first root is the project; the others (models, for example) are only referenced.
$roots=List $m.roots;$to=@{};$auto=!$Root
function Busy($p){(Test-Path -LiteralPath $p) -and (!(Test-Path -LiteralPath $p -PathType Container) -or @(Get-ChildItem -LiteralPath $p -Force|Select-Object -First 1).Count)}
$ids=@($disks|ForEach-Object {$_.DeviceID})
if($auto){
 $o=$roots[0].original.TrimEnd('\');$leaf=Split-Path $o -Leaf
 $try=@(if((Split-Path $o -Qualifier) -in $ids){$o})+@($ids|ForEach-Object {"$_\$leaf"})+"$($ids[0])\$leaf-restored-$(Get-Date -Format yyyyMMdd)"
 $Root=$try|Where-Object {!(Busy $_)}|Select-Object -First 1;if(!$Root){throw 'Every automatic location already has content. Use -Root with a new folder.'}
}
$to[$roots[0].name]=$Root
foreach($e in @($Map|Where-Object {$_}|ForEach-Object {$_ -split '[,;]'})){if($e -notmatch '^\s*([^=]+?)\s*=\s*(.+?)\s*$'){throw "-Map expects name=path: $e"};if($Matches[1] -notin @($roots|Select-Object -Skip 1|ForEach-Object {$_.name})){throw "Unknown root name: $($Matches[1])"};$to[$Matches[1]]=$Matches[2]}
foreach($r in $roots|Select-Object -Skip 1){if(!$to[$r.name]){
 $tail=Split-Path $r.original.TrimEnd('\') -NoQualifier
 $hit=$ids|ForEach-Object {"$_$tail"}|Where-Object {Test-Path -LiteralPath $_}|Select-Object -First 1
 $to[$r.name]=if($hit){$hit}else{"$(Split-Path $Root -Qualifier)$tail"}
}}
foreach($k in @($to.Keys)){
 # The path is written into source code strings, so only characters that are safe in every quoting style are accepted.
 if($to[$k] -notmatch '^[A-Za-z]:(\\[A-Za-z0-9_-]+)+\\?$'){throw "Use a drive letter plus ASCII letters, digits, _ or -: $($to[$k])"}
 $to[$k]=$to[$k].TrimEnd('\');if((Split-Path $to[$k] -Qualifier) -notin $ids){throw "$(Split-Path $to[$k] -Qualifier) is not a local fixed disk here."}
 Say "ROOT  $k -> $($to[$k])$(if(!(Test-Path -LiteralPath $to[$k])){' (does not exist yet)'})"
}
$Root=$to[$roots[0].name];$marker=(List $m.files|Select-Object -First 1).path
if(Busy $Root){$block.Add("$Root already has content; choose a new folder.")}
if($Root -match '(?i)^[A-Z]:\\(?:Windows|ProgramData)(?:\\|$)|^[A-Z]:\\(?:Users|Program Files)$'){$block.Add("$Root is a system location.")}
for($up=$Root;$up;$up=Split-Path $up -Parent){if(Test-Path -LiteralPath $up){
 if((Get-Item -LiteralPath $up -Force).Attributes -band [IO.FileAttributes]::ReparsePoint){$block.Add("$up is a link or junction.")}
 if($up -ne $Root -and $marker -and (Test-Path -LiteralPath (Join-Path $up $marker))){$block.Add("$up looks like an existing installation; not restoring inside it.")}
}}

# 3. The whole package is verified in memory before anything can be written
$items=New-Object Collections.Generic.List[object];$bad=New-Object Collections.Generic.List[string];$base=(Join-Path $PSScriptRoot 'files').TrimEnd('\')
foreach($f in List $m.files){
 $p=[IO.Path]::GetFullPath((Join-Path $base $f.path))
 if($f.path -match '(^|[\\/])\.\.([\\/]|$)|:' -or !$p.StartsWith($base+'\',[StringComparison]::OrdinalIgnoreCase)){$bad.Add("unsafe path $($f.path)");continue}
 if(!(Test-Path -LiteralPath $p -PathType Leaf)){$bad.Add("missing $($f.path)");continue}
 $b=[IO.File]::ReadAllBytes($p);if($b.Length -ne $f.bytes -or (HashBytes $b) -cne $f.sha256){$bad.Add("hash differs $($f.path)");continue}
 $items.Add([pscustomobject]@{path=$f.path.Replace('/','\');bytes=$b;sha256=$f.sha256;mtime=(Utc $f.mtimeUtc);remap=$f.remap;newSha=$null})
}
Say "PACK  $(@(List $m.files).Count) files, manifest SHA-256 $(HashBytes $mb)"
if($bad.Count){$bad|Select-Object -First 20|ForEach-Object {Say "  ! $_"};$block.Add("$($bad.Count) package files failed verification.")}else{Say 'PACK  every file matches its SHA-256'}
if(@(List $m.conflicts).Count){Say "PACK  not included because of conflicts at packaging time: $(@(List $m.conflicts) -join ', ')"}

# 4. Rewrite the old roots, only in files classed "map"
$strict=New-Object Text.UTF8Encoding($false,$true);$moved=@($roots|Where-Object {$_.original.TrimEnd('\') -ne $to[$_.name]})
$rules=@(foreach($r in $moved|Sort-Object {-$_.original.Length}){
 $s=@($r.original.TrimEnd('\') -split '\\'|ForEach-Object {[regex]::Escape($_)})
 [pscustomobject]@{rx='(?i)(?<![A-Za-z0-9])'+$s[0]+'(?<sep>\\\\|\\|/)'+(@($s|Select-Object -Skip 1) -join '\k<sep>')+'(?![A-Za-z0-9_-])';new=$to[$r.name]}
})
# One pass over all roots, so a freshly written path is never rewritten again.
$script:rules=$rules
$swap=[Text.RegularExpressions.MatchEvaluator]{param($x)foreach($r in $script:rules){$y=[regex]::Match($x.Value,"^$($r.rx)`$");if($y.Success){return $r.new.Replace('\',$y.Groups['sep'].Value)}};$x.Value}
$any=(@($rules|ForEach-Object {'(?:'+$_.rx.Replace('(?<sep>','(?:').Replace('\k<sep>','(?:\\\\|\\|/)')+')'}) -join '|')
$needs=@{};$rewritten=0
foreach($i in $items){
 $code=$i.path -match '(?i)\.(?:ps1|psm1|py|sh|js|ts)$';if(!$code -and !($rules -and $i.remap -eq 'map')){continue}
 try{$t=$strict.GetString($i.bytes)}catch{if($rules -and $i.remap -eq 'map'){$block.Add("$($i.path) is not UTF-8 and cannot be rewritten safely.")};continue}
 if($rules -and $i.remap -eq 'pinned'){$block.Add("$($i.path) is hash-pinned by another script and cannot be rewritten; restore to the original roots.")}
 if($rules -and $i.remap -eq 'map'){$n=[regex]::Replace($t,$any,$swap);if($n -cne $t){$t=$n;$i.bytes=$strict.GetBytes($n);$i.newSha=HashBytes $i.bytes;$rewritten++}}
 if($code){foreach($x in [regex]::Matches($t,'(?<![A-Za-z0-9])[A-Z]:[\\/]+(?:Program Files[^\\/''"]*)?[^\s''"`<>|*?;,(){}\[\]$:]+(?<v>\$)?')){
  $p=$x.Value.TrimEnd('$') -replace '[\\/]+','\';if($x.Groups['v'].Success){$p=Split-Path $p -Parent};$p=$p.TrimEnd('\','.');if($p.Length -lt 5){continue}
  if(!$needs[$p]){$needs[$p]=New-Object Collections.Generic.HashSet[string]};[void]$needs[$p].Add($i.path)
 }}
}
$made=@{};foreach($i in $items){for($d=Join-Path $Root $i.path;$d;$d=Split-Path $d -Parent){$made[$d.ToLowerInvariant()]=1}}
$lack=@($needs.Keys|Where-Object {!$made[$_.ToLowerInvariant()] -and !(Test-Path -LiteralPath $_)}|Sort-Object)
Say "PATHS $(if($rules){"$rewritten files rewritten for the new roots"}else{'same roots as before, nothing to rewrite'}); $($lack.Count) hard-coded paths in scripts do not exist here"
$lack|Select-Object -First 12|ForEach-Object {Say "  ! $_  <- $(@($needs[$_])[0])$(if($needs[$_].Count -gt 1){" +$($needs[$_].Count-1)"})"}
if($lack.Count -gt 12){Say "  ... the full list is written to restore-receipt.json with -Apply"}

# 5. Runtime, models, assets: presence and size only, unless -VerifyAssets
$ready=$true
foreach($r in List $m.runtime){if(Test-Path -LiteralPath (Join-Path (Join-Path $Root $r.path) $r.probe)){Say "RUN   found    $($r.name)"}else{$ready=$false;Say "RUN   missing  $($r.name)";$steps.Add("$($r.name): $(([string]$r.install).Replace('{ROOT}',$Root)) $($r.source)")}}
foreach($x in List $m.models){
 $p=Join-Path $to[$(if($x.root){$x.root}else{$roots[-1].name})] $x.path;$i=if(Test-Path -LiteralPath $p -PathType Leaf){Get-Item -LiteralPath $p}
 if($i -and $i.Length -eq $x.bytes){Say "MODEL found    $($x.path) (name and size only)"}else{$ready=$false;Say "MODEL $(if($i){'wrong size'}else{'missing '}) $($x.path)  $(GB $x.bytes)  $($x.licence)  $($x.source)"}
}
function CheckAssets($at,[switch]$Hash){
 $r=@{ok=0;missing=0;wrong=0;time=0;hashed=0}
 foreach($a in List $m.assets){
  $p=Join-Path $at $a.path;if(!(Test-Path -LiteralPath $p -PathType Leaf)){$r.missing++;continue}
  $i=Get-Item -LiteralPath $p;if($i.Length -ne $a.bytes){$r.wrong++;continue}
  if($Hash -and $a.sha256){if((Get-FileHash -LiteralPath $p -Algorithm SHA256).Hash -ine $a.sha256){$r.wrong++;continue};$r.hashed++}
  if([Math]::Abs(($i.LastWriteTimeUtc-(Utc $a.mtimeUtc)).TotalSeconds) -gt 2){$r.time++};$r.ok++
 };$r
}
$total=@(List $m.assets).Count
if($total){
 if($BackupRoot){$a=CheckAssets $BackupRoot;Say "ASSET backup: $($a.ok)/$total match by size, $($a.missing) missing, $($a.wrong) different"}
 $a=CheckAssets $Root -Hash:$VerifyAssets;Say "ASSET target: $($a.ok)/$total present, $($a.missing) missing, $($a.wrong) different, $($a.time) with a changed time$(if($VerifyAssets){", $($a.hashed) checked by SHA-256"})"
 if($a.missing -or $a.wrong -or $a.time -or !$VerifyAssets){$ready=$false}
}
if($m.resume){
 if(@(List $m.inFlight).Count){$ready=$false;Say "RESUME $(@(List $m.inFlight).Count) job(s) were in flight on the old machine. Collect them there first; do not submit them again."}
 # A marker alone does not prove that the restored project is complete or unchanged.
 if($bad.Count -or @(List $m.conflicts).Count -or !$marker -or $steps.Count){$ready=$false}
 if($ready){
  foreach($i in $items){
   $p=Join-Path $Root $i.path
   $expected=if($i.newSha){$i.newSha}else{$i.sha256}
   if(!(Test-Path -LiteralPath $p -PathType Leaf) -or (Get-FileHash -LiteralPath $p -Algorithm SHA256).Hash -ine $expected){
    $ready=$false;Say "RESUME target file missing or changed: $($i.path)";break
   }
  }
 }
 if($ready){Say "RESUME checks passed. Make sure the old machine is not running the same work, then run it yourself: $(([string]$m.resume.command).Replace('{ROOT}',$Root))"}
 else{Say 'RESUME withheld until files, runtime, models and assets are all in place (assets need -VerifyAssets).'}
}

# 6. Apply: write to a staging folder, read back, then rename
if($block.Count){$block|Select-Object -Unique|ForEach-Object {Say "REFUSE $_"}}
if(!$Apply){Say "RESULT plan only, nothing written$(if(!$block.Count){"; -Apply would write $($items.Count) files to $Root"})"}
elseif($block.Count){Say 'RESULT refused, nothing written';exit 2}
else{
 $stage="$Root.partial";if(Test-Path -LiteralPath $stage){Say "RESULT refused: $stage is left over from an interrupted run; check it and move it away first";exit 2}
 foreach($i in $items){
  $p=Join-Path $stage $i.path;[void][IO.Directory]::CreateDirectory((Split-Path $p -Parent));[IO.File]::WriteAllBytes($p,$i.bytes)
  if((HashBytes ([IO.File]::ReadAllBytes($p))) -cne $(if($i.newSha){$i.newSha}else{$i.sha256})){throw "Read-back differs: $p"}
  [IO.File]::SetLastWriteTimeUtc($p,$i.mtime)
 }
 $receipt=[ordered]@{restoredAt=[DateTimeOffset]::Now.ToString('o');roots=$to;manifestSHA256=(HashBytes $mb);files=$items.Count
  rewritten=@($items|Where-Object {$_.newSha}|ForEach-Object {[ordered]@{path=$_.path;sourceSHA256=$_.sha256;restoredSHA256=$_.newSha}})
  missingPaths=@($lack|ForEach-Object {[ordered]@{path=$_;usedBy=@($needs[$_])}})}
 [IO.File]::WriteAllText((Join-Path $stage 'restore-receipt.json'),($receipt|ConvertTo-Json -Depth 6),(New-Object Text.UTF8Encoding($false)))
 if(Test-Path -LiteralPath $Root){[IO.Directory]::Delete($Root)}   # only succeeds on an empty folder
 [IO.Directory]::Move($stage,$Root);Say "RESULT restored $($items.Count) files to $Root ($rewritten rewritten), all read back"
}
if($steps.Count){Say 'TODO  by hand, from the official sources:';$n=0;foreach($s in $steps){$n++;Say "  $n. $s"}}
