param([ValidateSet('Install','Uninstall')][string]$Mode='Install')
$ErrorActionPreference='Stop'
function Hash($p){if(Test-Path -LiteralPath $p -PathType Leaf){(Get-FileHash -LiteralPath $p -Algorithm SHA256).Hash}}
function Valid($p){$p -and (Test-Path -LiteralPath (Join-Path $p 'platform\steam\PBZ.exe')) -and (Test-Path -LiteralPath (Join-Path $p 'ProjectPBZ\Content\Paks'))}
function IsMod($p){$p -match '(?i)(^platform\\steam\\ue4ss\\Mods\\FeiXuePoseInspect\\Scripts\\main\.lua$|^ProjectPBZ\\Content\\Paks\\~mods\\(PBZOutfit_FeiXue_P|pakchunk708[67]-Windows_P)\.(pak|ucas|utoc)$)'}
function SafePath($p){if([IO.Path]::IsPathRooted($p) -or $p -match '(^|[\\/])\.\.([\\/]|$)|:'){throw "Unsafe manifest path: $p"}; $p}
function Put($src,$dst){New-Item -ItemType Directory -Force -Path (Split-Path $dst) | Out-Null; Copy-Item -LiteralPath $src -Destination $dst -Force}
try {
 if(Get-Process PBZ,ProjectPBZ,ProjectPBZ-Win64-Shipping -ErrorAction SilentlyContinue){throw 'Close the game first.'}
 $GameRoot=Split-Path -Parent $PSScriptRoot; if(!(Valid $GameRoot)){throw 'Move the extracted mod folder directly into the PBZ game root, then run this CMD again.'}; $GameRoot=(Resolve-Path -LiteralPath $GameRoot).Path
 $state=Join-Path $GameRoot '.FeiXueInstaller'; $record=Join-Path $state 'state.json'; $reg='platform\steam\ue4ss\Mods\mods.txt'; $regPath=Join-Path $GameRoot $reg
 $old=@(); $registered=$false; if(Test-Path $record){$o=Get-Content $record -Raw|ConvertFrom-Json; $old=@($o.Files); $registered=[bool]$o.Registered}
 $desired=@(); if($Mode -eq 'Install'){
 $payload=Join-Path $PSScriptRoot 'Payload'; $rows=@(Import-Csv (Join-Path $PSScriptRoot 'PayloadManifest.csv')); if(!$rows.Count){throw 'Empty manifest'}
 foreach($r in $rows){$p=SafePath $r.Path; $src=Join-Path $payload $p; if((Hash $src) -ne $r.SHA256 -or (Get-Item -LiteralPath $src).Length -ne [long]$r.Bytes){throw "Package verification failed: $p"}; if($p -ne $reg){$desired+=$r}}
 } elseif(!(Test-Path $record)){throw 'No installer-managed installation found. No files removed.'}
 $changes=@(); $next=@(); foreach($r in $old){$p=SafePath $r.Path; if(!(IsMod $p)){throw 'Invalid state record'}; if((Hash (Join-Path $GameRoot $p)) -ne $r.SHA256){throw "Installed file changed or missing: $p"}; if($p -notin @($desired.Path)){$changes+=@{Path=$p;Source=$null}}}
 foreach($r in $desired){$p=$r.Path; $dst=Join-Path $GameRoot $p; $h=Hash $dst; $owned=$p -in @($old.Path); if($h -and !$owned -and $h -ne $r.SHA256){throw "Existing file conflict: $p"}; if((IsMod $p) -and ($owned -or !$h)){$next+=[pscustomobject]@{Path=$p;SHA256=$r.SHA256}}; if($h -ne $r.SHA256){$changes+=@{Path=$p;Source=(Join-Path $payload $p)}}}
 $lines=@(); if(Test-Path $regPath){$lines=@(Get-Content -LiteralPath $regPath)}; $matches=@($lines|Where-Object {$_ -match '^\s*FeiXuePoseInspect\s*:'}); if($matches.Count -gt 1){throw 'Duplicate FeiXue registration'}
 $editReg=$false; if($Mode -eq 'Install'){if(!$matches.Count){$lines+= 'FeiXuePoseInspect : 1'; $registered=$true; $editReg=$true}elseif($matches[0] -notmatch '^\s*FeiXuePoseInspect\s*:\s*1\s*$'){throw 'Existing FeiXue registration is disabled or customized'}}elseif($registered){if($matches.Count -and $matches[0] -notmatch '^\s*FeiXuePoseInspect\s*:\s*1\s*$'){throw 'Registration changed'}; $lines=@($lines|Where-Object {$_ -notmatch '^\s*FeiXuePoseInspect\s*:\s*1\s*$'}); $editReg=$true}
 Write-Host "Game: $GameRoot | $Mode | $($changes.Count) file changes"; if((Read-Host 'Proceed? [Y/N]') -notmatch '^y$'){throw 'Cancelled'}
 $txn=Join-Path $state ('transaction-'+[guid]::NewGuid().ToString()); New-Item -ItemType Directory -Path $txn -Force|Out-Null; $journal=@();
 try {
 foreach($c in $changes){$dst=Join-Path $GameRoot $c.Path; $backup=Join-Path $txn $c.Path; $exists=Test-Path -LiteralPath $dst; if($exists){Put $dst $backup}; $journal+=@{Dest=$dst;Backup=$backup;Exists=$exists}; if($c.Source){Put $c.Source $dst; if((Hash $dst) -ne (Hash $c.Source)){throw 'Copy verification failed'}}else{Remove-Item -LiteralPath $dst}}
 if($editReg){$backup=Join-Path $txn 'registration.bak'; $exists=Test-Path $regPath; if($exists){Put $regPath $backup}; $journal+=@{Dest=$regPath;Backup=$backup;Exists=$exists}; New-Item -ItemType Directory -Force -Path (Split-Path $regPath)|Out-Null; [IO.File]::WriteAllLines($regPath,[string[]]$lines,(New-Object System.Text.UTF8Encoding($false)))}
 $backup=Join-Path $txn 'state.bak'; $exists=Test-Path $record; if($exists){Put $record $backup}; $journal+=@{Dest=$record;Backup=$backup;Exists=$exists}; if($Mode -eq 'Install'){@{Files=@($next);Registered=$registered}|ConvertTo-Json -Depth 5|Set-Content -LiteralPath $record -Encoding UTF8}else{Remove-Item -LiteralPath $record}
 }catch{ $failure=$_; for($i=$journal.Count-1;$i -ge 0;$i--){$j=$journal[$i]; if($j.Exists){Put $j.Backup $j.Dest}elseif(Test-Path -LiteralPath $j.Dest){Remove-Item -LiteralPath $j.Dest}}; throw $failure }
 Remove-Item -LiteralPath $txn -Recurse -Force; Write-Host 'Completed. Shared dependencies are retained on uninstall.' -ForegroundColor Green; exit 0
}catch{Write-Host $_.Exception.Message -ForegroundColor Red; exit 1}
