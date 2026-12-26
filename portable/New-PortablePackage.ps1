#Requires -Version 7.0
<#
Builds or refreshes a small, text-only recovery package from an allowlist. One-way: project -> package.
  plan (default, writes nothing):  pwsh -File New-PortablePackage.ps1 -Config portable.json -Destination X:\my-package
  write:                           add -Apply
A package file that changed since the last run is reported as a conflict and never overwritten. Nothing is ever deleted,
except this script's own temporary copy when a write fails.
Models, media and other large assets are indexed (path, size, time) but never copied.
#>
[CmdletBinding()]
param([Parameter(Mandatory)][string]$Config,[Parameter(Mandatory)][string]$Destination,[switch]$HashAssets,[switch]$Apply)
$ErrorActionPreference='Stop'
[Console]::OutputEncoding=[Text.Encoding]::UTF8
$Config=(Resolve-Path -LiteralPath $Config).ProviderPath
$c=Get-Content -LiteralPath $Config -Raw|ConvertFrom-Json
$source=[IO.Path]::GetFullPath($c.sourceRoot).TrimEnd('\')
$Destination=[IO.Path]::GetFullPath($Destination).TrimEnd('\')
if(!(Test-Path -LiteralPath $source -PathType Container)){throw "sourceRoot not found: $source"}
if(($Destination+'\').StartsWith($source+'\','OrdinalIgnoreCase') -or ($source+'\').StartsWith($Destination+'\','OrdinalIgnoreCase')){throw 'The package and the project must not contain each other.'}
if(@($c.roots).Count -lt 1 -or [IO.Path]::GetFullPath($c.roots[0].original).TrimEnd('\') -ine $source){throw 'roots[0].original must be the same folder as sourceRoot.'}
function Sha($p){(Get-FileHash -LiteralPath $p -Algorithm SHA256).Hash.ToLowerInvariant()}
function RejectLink($i){while($i){if($i.Attributes.HasFlag([IO.FileAttributes]::ReparsePoint)){throw "Link or junction in path: $($i.FullName)"};$i=if($i.PSIsContainer){$i.Parent}else{$i.Directory}}}
RejectLink (Get-Item -LiteralPath $source -Force)
if(Test-Path -LiteralPath $Destination){RejectLink (Get-Item -LiteralPath $Destination -Force)}
function GlobRegex($g){'(?i)^'+([regex]::Escape($g.Replace('\','/')) -replace '\\\*\\\*/','(?:.*/)?' -replace '\\\*\\\*','.*' -replace '\\\*','[^/]*' -replace '\\\?','[^/]')+'$'}
function Expand($globs){
 # Walks only below the literal part of each pattern, and never into links.
 $found=[Collections.Generic.SortedSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
 foreach($g in $globs){
  $g=$g.Replace('\','/').TrimStart('/');if($g -match '(^|/)\.\.(/|$)|:'){throw "Unsafe pattern: $g"}
  $literal=@();foreach($s in $g -split '/'){if($s -match '[*?]'){break};$literal+=$s}
  $start=Join-Path $source ($literal -join '\');$rx=GlobRegex $g
  if(Test-Path -LiteralPath $start -PathType Leaf){[void]$found.Add($g);continue}
  if(!(Test-Path -LiteralPath $start -PathType Container)){Write-Warning "Nothing matches: $g";continue}
  $stack=[Collections.Generic.Stack[string]]::new();$stack.Push($start)
  while($stack.Count){foreach($i in Get-ChildItem -LiteralPath $stack.Pop() -Force){
   if($i.Attributes.HasFlag([IO.FileAttributes]::ReparsePoint)){continue}
   if($i.PSIsContainer){$stack.Push($i.FullName);continue}
   $r=[IO.Path]::GetRelativePath($source,$i.FullName).Replace('\','/');if($r -match $rx){[void]$found.Add($r)}
  }}
 }
 $found
}
$deny=@(
 '-----BEGIN [A-Z ]*PRIVATE KEY','\bgh[pousr]_[A-Za-z0-9]{25,}','\bgithub_pat_[A-Za-z0-9_]{25,}','\bsk-(?:proj-|ant-)?[A-Za-z0-9_-]{30,}','\bAIza[A-Za-z0-9_-]{35}','\bhf_[A-Za-z0-9]{30,}','\bxox[abp]-[A-Za-z0-9-]{10,}','\bAKIA[0-9A-Z]{16}','\beyJ[A-Za-z0-9_-]{15,}\.eyJ',
 '(?i)(?:password|api[_-]?key|client[_-]?secret|access[_-]?token|refresh[_-]?token|cookie|authorization)["'']?\s*[:=]\s*["''][A-Za-z0-9_./+=-]{16,}["'']'
)+@($c.denyPatterns|Where-Object {$_})
$ext=@($c.extensions);$max=if($c.maxFileBytes){[long]$c.maxFileBytes}else{2MB}
$skip=@($c.exclude|Where-Object {$_}|ForEach-Object {GlobRegex $_});$verbatim=@($c.keepVerbatim|Where-Object {$_}|ForEach-Object {GlobRegex $_})
$statePath="$Config.state.json";$state=@{}
if(Test-Path -LiteralPath $statePath){$state=Get-Content -LiteralPath $statePath -Raw|ConvertFrom-Json -AsHashtable}
$changed=@();$conflict=@();$excluded=@();$same=0
function Publish($name,$from,$hash,[byte[]]$snapshot){
 $target=[IO.Path]::GetFullPath((Join-Path $Destination $name));$key="$Destination|$name"
 if(!$target.StartsWith($Destination+'\','OrdinalIgnoreCase')){throw "Unsafe path: $name"}
 $has=Test-Path -LiteralPath $target
 if($has){
  RejectLink (Get-Item -LiteralPath $target -Force);$remote=Sha $target
  if($remote -ceq $hash){$script:same++;$state[$key]=$hash;return $true}
  if($remote -cne $state[$key]){$script:conflict+=$name;return $false}
 }
 $script:changed+=$name
 if(!$Apply){return $true}
 $parent=[IO.Path]::GetDirectoryName($target);[void][IO.Directory]::CreateDirectory($parent);RejectLink (Get-Item -LiteralPath $parent -Force)
 # A new name each time, removed on failure: a leftover from an interrupted run must not block the next one.
 $part="$target.$([guid]::NewGuid().ToString('N')).part"
 $created=$false
 try{
  # Only release checked snapshot bytes into the destination. A unique
  # CreateNew stream also means a collision cannot overwrite another file.
  $out=[IO.File]::Open($part,[IO.FileMode]::CreateNew,[IO.FileAccess]::Write,[IO.FileShare]::None);$created=$true
  try{
   if($null -ne $snapshot){$out.Write($snapshot,0,$snapshot.Length)}
   else{$inputFile=[IO.File]::OpenRead($from);try{$inputFile.CopyTo($out)}finally{$inputFile.Dispose()}}
  }finally{$out.Dispose()}
  if((Sha $part) -cne $hash){throw "Source changed while copying: $name"}
  if($has -and (Sha $target) -cne $remote){throw "Package changed while copying: $name"}
  [IO.File]::Move($part,$target,$has)
 }finally{if($created){try{[IO.File]::Delete($part)}catch{Write-Warning "Could not remove temporary file: $part"}}}
 if((Sha $target) -cne $hash){throw "Read-back differs: $name"}
 $state[$key]=$hash;$true
}
$items=@();$pins=[Collections.Generic.HashSet[string]]::new([StringComparer]::OrdinalIgnoreCase)
$rootRx=(@($c.roots)|ForEach-Object {(@($_.original.TrimEnd('\') -split '\\')|ForEach-Object {[regex]::Escape($_)}) -join '[\\/]+'}) -join '|'
try{
 foreach($r in Expand $c.include){
  $p=Join-Path $source $r;$i=Get-Item -LiteralPath $p -Force
  if(@($skip|Where-Object {$r -match $_}).Count){continue}
  if([IO.Path]::GetExtension($r) -notin $ext -or $i.Length -gt $max){$excluded+="$r (type or size)";continue}
  RejectLink $i
  # Scan, count, hash and publish one snapshot. The live source can change
  # after this read; its new unscanned bytes must never enter the package.
  $bytes=[IO.File]::ReadAllBytes($p)
  if($bytes.LongLength -gt $max){$excluded+="$r (type or size)";continue}
  $raw=[IO.MemoryStream]::new($bytes);$reader=[IO.StreamReader]::new($raw)
  try{
   $text=$reader.ReadToEnd();$raw.Position=0
   if($text.Contains([char]0)){$excluded+="$r (binary)";continue}
   if(@($deny|Where-Object {$text -cmatch $_}).Count){$excluded+="$r (possible secret or private data)";continue}
   $h=(Get-FileHash -InputStream $raw -Algorithm SHA256).Hash.ToLowerInvariant()
  }finally{$reader.Dispose()}
  if(!(Publish "files/$r" $p $h $bytes)){continue}
  if($r -match '(?i)\.(?:ps1|psm1|py|sh|js|ts)$'){foreach($m in [regex]::Matches($text,'(?i)(?<![0-9a-f])[0-9a-f]{64}(?![0-9a-f])')){[void]$pins.Add($m.Value)}}
  $items+=[pscustomobject]@{path=$r;bytes=$bytes.LongLength;sha256=$h;mtimeUtc=$i.LastWriteTimeUtc.ToString('o');mentionsRoot=($text -match "(?i)(?:$rootRx)(?![A-Za-z0-9_-])")}
 }
 $files=@(foreach($i in $items){
  # map: rewrite when the root moves; pinned: another script checks its hash, so it cannot be rewritten; record: history, left as is
  $class=if(!$i.mentionsRoot){'none'}elseif($pins.Contains($i.sha256)){'pinned'}elseif([IO.Path]::GetExtension($i.path) -in @($c.remapExtensions) -and !@($verbatim|Where-Object {$i.path -match $_}).Count){'map'}else{'record'}
  [ordered]@{path=$i.path;bytes=$i.bytes;sha256=$i.sha256;mtimeUtc=$i.mtimeUtc;remap=$class}
 })
 $assets=@(foreach($r in Expand @($c.assets|Where-Object {$_})){$i=Get-Item -LiteralPath (Join-Path $source $r);[ordered]@{path=$r;bytes=$i.Length;mtimeUtc=$i.LastWriteTimeUtc.ToString('o');sha256=if($HashAssets){Sha $i.FullName}else{$null}}})
 $flight=@(if($c.resume.inFlight -and (Test-Path -LiteralPath (Join-Path $source $c.resume.inFlight))){Get-ChildItem -LiteralPath (Join-Path $source $c.resume.inFlight) -File -Force|ForEach-Object Name})
 $doc=[ordered]@{format='portable-package/1';createdAt=[DateTimeOffset]::Now.ToString('o');roots=$c.roots;tools=@($c.tools);runtime=@($c.runtime);models=@($c.models);resume=$c.resume;inFlight=$flight;conflicts=$conflict;files=$files;assets=$assets}
 if($Apply){
  [void](Publish 'Restore-PortablePackage.ps1' (Join-Path $PSScriptRoot 'Restore-PortablePackage.ps1') (Sha (Join-Path $PSScriptRoot 'Restore-PortablePackage.ps1')))
  $tmp=[IO.Path]::GetTempFileName()
  try{[IO.File]::WriteAllText($tmp,($doc|ConvertTo-Json -Depth 8));$manifestHash=Sha $tmp;[void](Publish 'manifest.json' $tmp $manifestHash)}finally{[IO.File]::Delete($tmp)}
 }
}finally{
 # Remember what was already written, even after a failure, so the next run does not mistake it for a conflict.
 if($Apply){[IO.File]::WriteAllText($statePath,($state|ConvertTo-Json))}
}
[ordered]@{mode=if($Apply){'APPLIED'}else{'PLAN'};files=$files.Count;bytes=[long]($files|ForEach-Object {$_.bytes}|Measure-Object -Sum).Sum;assetsIndexedNotCopied=$assets.Count;changed=$changed;unchanged=$same;conflict=$conflict;excluded=$excluded;inFlight=$flight.Count;manifestSHA256=$manifestHash;deleted=0}|ConvertTo-Json
if($conflict){exit 3}
