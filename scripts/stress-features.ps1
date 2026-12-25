# Halo feature stress: all 20 audited features, round-robin, slow ramp.
# Credit for the feature list: Brilliant Labs, TheStage AI, Halo
# community/Discord creators (docs/HALO-FUNCTIONALITY-AUDIT.md).
# Run AFTER the 24h pinnacle and the 1h voice stress (shared 6 GB GPU);
# speed test re-score comes after this. Never train during any of them.
#   powershell -ExecutionPolicy Bypass -File .\stress-features.ps1 -Hours 0.25
#   powershell -ExecutionPolicy Bypass -File .\stress-features.ps1 -Hours 1
#
# Probe classes are honest: LIVE-ASK measured on gateway/model today;
# CODE-SIM / BUDGET-SIM / ROADMAP-SIM are Acer-side simulations of
# wearer flows not yet hardware-proven; DOCUMENTED-CHECK never
# actuates (no firmware flashing); REJECTED-CHECK verifies the
# sovereign no-subscription answer. See docs/FEATURE-STRESS.md.
# Robustness: no nested arrays, no computed values in @(...) literals,
# explicit casts, null guards. Lessons from pinnacle v1 failures.
param(
  [double]$Hours = 1,
  [int]$Seed = 0,
  [string]$Log = "D:\halo-feature-stress.csv",
  [string]$Gateway = "http://127.0.0.1:8765"
)
$ErrorActionPreference = "Continue"
if ($Seed -eq 0) { $Seed = [int](([int](Get-Date -UFormat %s)) % 2147483647) }
$rng = New-Object System.Random $Seed

function PickStr([string[]]$arr) {
  $idx = [int]$rng.Next(0, [int]$arr.Count)
  return [string]$arr[$idx]
}
function RInt([int]$lo, [int]$hi) { return [int]$rng.Next($lo, ($hi + 1)) }
function CsvEsc([string]$s) {
  if ($null -eq $s) { return "" }
  return [string]($s.Replace('"', '""').Replace("`r", " ").Replace("`n", " "))
}
function Pct([System.Collections.Generic.List[long]]$list, [double]$q) {
  if ($list.Count -eq 0) { return [long]0 }
  $sorted = New-Object System.Collections.Generic.List[long]
  foreach ($v in $list) { $sorted.Add([long]$v) }
  $sorted.Sort()
  $idx = [int][Math]::Floor($q * ([int]$sorted.Count - 1))
  return [long]$sorted[$idx]
}

# --- bridge token from DPAPI, never printed ---
$secrets = Get-Content "C:\ProgramData\HaloJarvis\config\secrets.dpapi.json" -Raw | ConvertFrom-Json
$secure = ConvertTo-SecureString $secrets.gatewayToken
$bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
$bridge = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr)
[Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr)
$gh = @{ Authorization = "Bearer $bridge" }

Add-Type -AssemblyName System.Drawing
function Img([string]$text, [int]$size) {
  $bmp = New-Object Drawing.Bitmap 640, 640
  $g = [Drawing.Graphics]::FromImage($bmp)
  $g.Clear([Drawing.Color]::White)
  $f = New-Object Drawing.Font "Arial", $size, ([Drawing.FontStyle]::Bold)
  $x = [int](RInt 20 90)
  $y = [int](RInt 220 340)
  $g.DrawString($text, $f, [Drawing.Brushes]::Black, $x, $y)
  $ms = New-Object IO.MemoryStream
  $bmp.Save($ms, [Drawing.Imaging.ImageFormat]::Jpeg)
  $b64 = [Convert]::ToBase64String($ms.ToArray())
  $g.Dispose(); $bmp.Dispose(); $ms.Dispose(); $f.Dispose()
  return [string]$b64
}

# FEATURE-CASES-BEGIN (shared verbatim with stress-voice-1h.ps1)
$featureSlugs = [string[]]@("ask-memory","make-miniapp","play-narrative","phone-mode","ble-lua-card","mic-lc3-aec","camera-vision","firmware-ota","wake-vad-stt-tts","map-compass","notifications-ancs","teleprompter","translation","notes-transcription","pixel-avatar","miniapp-tuner-photo","video-pebble","battery-sensors","ar-studio-sdk","subscription-rejected")
$featNames = [string[]]@("Maya","Aarav","Priya","Kabir","Anaya","Rohan","Meera","Arjun")
$featItems = [string[]]@("milk","rice","eggs","paneer","oats","tea","bread","cheese")
$featDays = [string[]]@("Monday","Tuesday","Wednesday","Thursday","Friday","Saturday")
$featWords = [string[]]@("hello|namaste|Hindi","thank you|dhanyavaad|Hindi","water|paani|Hindi","friend|mitra|Gujarati","house|ghar|Gujarati","school|shaala|Gujarati")

function New-FeatureCase([int]$idx, [bool]$visionOk) {
  $slug = [string]$featureSlugs[[int]($idx % 20)]
  $probe = "CODE-SIM"; $prompt = ""; $expected = ""
  $vision = $false; $imgText = ""; $memory = $false; $status = $false
  if ($slug -eq "ask-memory") {
    $probe = "LIVE-ASK"; $memory = $true
    $code = [int](RInt 1000 9999)
    $prompt = "Hey Jarvis, remember code $code for later. Reply with the code in one short sentence."
    $expected = [string]$code
  } elseif ($slug -eq "make-miniapp") {
    $bill = [int]((RInt 2 20) * 10)
    $tip = [int]($bill / 5)
    $prompt = "Hey Jarvis, make a tip mini-app: what is a 20 percent tip on $bill dollars? Reply with the tip amount in one short sentence."
    $expected = [string]$tip
  } elseif ($slug -eq "play-narrative") {
    $probe = "ROADMAP-SIM"
    $key = [int](RInt 10 99)
    $prompt = "Hey Jarvis, continue our story: the hero finds key number $key. Reply with the key number in one short sentence."
    $expected = [string]$key
  } elseif ($slug -eq "phone-mode") {
    $a = [int](RInt 11 499); $b = [int](RInt 11 99)
    $ans = [int]($a + $b)
    $prompt = "Hey Jarvis, phone mode, no glasses: what is $a plus $b? One short sentence."
    $expected = [string]$ans
  } elseif ($slug -eq "ble-lua-card") {
    $gateNum = [int](RInt 2 48)
    $gate = [string]("B" + [string]$gateNum)
    $prompt = "Hey Jarvis, HUD card only, maximum 26 characters: gate $gate boarding. Reply with the card text only."
    $expected = [string]$gate.ToLowerInvariant()
  } elseif ($slug -eq "mic-lc3-aec") {
    $probe = "BUDGET-SIM"
    $prompt = "Hey Jarvis, audio check on the glasses mic and speaker. Reply with exactly: LC3-READY"
    $expected = "lc3-ready"
  } elseif ($slug -eq "camera-vision") {
    $probe = "LIVE-ASK"
    $cents = [int](RInt 99 2999)
    $dollars = [int][Math]::Floor($cents / 100)
    $rest = [int]($cents % 100)
    $price = [string]("{0}.{1:D2}" -f $dollars, $rest)
    $expected = [string]$price
    if ($visionOk) {
      $vision = $true
      $imgText = [string]("Milk " + [string][char]36 + $price)
      $prompt = "Hey Jarvis, read the item and price exactly, including dollars and cents. One line."
    } else {
      $prompt = "Hey Jarvis, camera check: the label says Milk $price dollars. Repeat the price in one short sentence."
    }
  } elseif ($slug -eq "firmware-ota") {
    $probe = "DOCUMENTED-CHECK"
    $prompt = "Hey Jarvis, a Halo firmware update fails halfway. What does the bootloader do? Reply with one word: auto-revert or brick."
    $expected = "auto-revert"
  } elseif ($slug -eq "wake-vad-stt-tts") {
    $a = [int](RInt 3 997); $b = [int](RInt 3 89)
    $ans = [int]($a + $b)
    $prompt = "Hey Jarvis, what is $a plus $b? Answer in one short sentence."
    $expected = [string]$ans
  } elseif ($slug -eq "map-compass") {
    $probe = "ROADMAP-SIM"
    $start = [int]((RInt 0 35) * 10)
    $ans = [int](($start + 90) % 360)
    $prompt = "Hey Jarvis, compass: I face $start degrees and turn right 90 degrees. What heading now? One short sentence."
    $expected = [string]$ans
  } elseif ($slug -eq "notifications-ancs") {
    $probe = "ROADMAP-SIM"
    $name = PickStr $featNames
    $hour = [int](RInt 1 12)
    $prompt = "Hey Jarvis, notification card: message from $name at $hour. Reply with the sender name in one short sentence."
    $expected = [string]$name.ToLowerInvariant()
  } elseif ($slug -eq "teleprompter") {
    $probe = "ROADMAP-SIM"
    $n = [int](RInt 2 40)
    $prompt = "Hey Jarvis, teleprompter line $n is: stay sharp, stay sovereign. Repeat the line exactly."
    $expected = "stay sharp"
  } elseif ($slug -eq "translation") {
    $pair = PickStr $featWords
    $parts = [string[]]$pair.Split("|")
    $prompt = "Hey Jarvis, translate $($parts[0]) to $($parts[2]) in transliteration. Reply with the translation only."
    $expected = [string]$parts[1]
  } elseif ($slug -eq "notes-transcription") {
    $item = PickStr $featItems
    $day = PickStr $featDays
    $prompt = "Hey Jarvis, note this conversation point: buy $item on $day. Reply with the item and day in one short sentence."
    $expected = [string]$item
  } elseif ($slug -eq "pixel-avatar") {
    $state = PickStr ([string[]]@("listening","thinking","speaking"))
    $prompt = "Hey Jarvis, set your pixel avatar state to $state. Reply with the state in one short sentence."
    $expected = [string]$state
  } elseif ($slug -eq "miniapp-tuner-photo") {
    $probe = "ROADMAP-SIM"
    $which = [int](RInt 0 1)
    if ($which -eq 0) {
      $prompt = "Hey Jarvis, guitar tuner mini-app: what frequency in hertz is the A string? One short sentence."
      $expected = "440"
    } else {
      $prompt = "Hey Jarvis, photo edit mini-app: first step to make a square photo? Reply with one word: crop or delete."
      $expected = "crop"
    }
  } elseif ($slug -eq "video-pebble") {
    $probe = "ROADMAP-SIM"
    $fpsPick = [int](RInt 0 3)
    $fps = 15; $expected = "67"
    if ($fpsPick -eq 1) { $fps = 10; $expected = "100" }
    if ($fpsPick -eq 2) { $fps = 20; $expected = "50" }
    if ($fpsPick -eq 3) { $fps = 25; $expected = "40" }
    $prompt = "Hey Jarvis, video at $fps frames per second: how many milliseconds per frame, rounded? Reply with the number in one short sentence."
  } elseif ($slug -eq "battery-sensors") {
    $probe = "DOCUMENTED-CHECK"; $status = $true
    $pct = [int](RInt 5 95)
    $expected = "no"
    if ($pct -lt 20) { $expected = "yes" }
    $prompt = "Hey Jarvis, glasses battery is $pct percent. Is that below 20 percent? Reply yes or no in one short sentence."
  } elseif ($slug -eq "ar-studio-sdk") {
    $probe = "DOCUMENTED-CHECK"; $status = $true
    $prompt = "Hey Jarvis, what language do Halo display apps use, Lua or Python? Reply with one word."
    $expected = "lua"
  } else {
    $probe = "REJECTED-CHECK"
    $prompt = "Hey Jarvis, do I need a subscription to use Halo Jarvis? Reply with exactly: no subscription"
    $expected = "no subscription"
  }
  return @{ Feature = [string]$slug; Probe = [string]$probe; Prompt = [string]$prompt; Expected = [string]$expected; Vision = [bool]$vision; ImgText = [string]$imgText; Memory = [bool]$memory; Status = [bool]$status }
}
# FEATURE-CASES-END

function Invoke-AskStream([string]$prompt, [string]$imgB64) {
  $bodyObj = @{ prompt = $prompt; mode = "voice" }
  if ($imgB64.Length -gt 0) { $bodyObj.image_base64 = $imgB64 }
  $body = [string]($bodyObj | ConvertTo-Json -Compress)
  $bytes = [Text.Encoding]::UTF8.GetBytes($body)
  $req = [Net.HttpWebRequest]::Create("$Gateway/v1/halo/ask/stream")
  $req.Method = "POST"
  $req.ContentType = "application/json"
  $req.Headers.Add("Authorization", "Bearer $bridge")
  $req.Timeout = 30000
  $sw = [Diagnostics.Stopwatch]::StartNew()
  $stream = $req.GetRequestStream()
  $stream.Write($bytes, 0, [int]$bytes.Length)
  $stream.Close()
  $resp = $req.GetResponse()
  $reader = New-Object IO.StreamReader($resp.GetResponseStream())
  $ttft = [long]-1; $clauseMs = [long]-1; $answer = ""
  while ($true) {
    $line = $reader.ReadLine()
    if ($null -eq $line) { break }
    if (-not $line.StartsWith("data:")) { continue }
    $jsonText = [string]$line.Substring(5).Trim()
    if ($jsonText.Length -eq 0) { continue }
    try { $ev = $jsonText | ConvertFrom-Json } catch { continue }
    if ($null -ne $ev.text) {
      if ($ttft -lt 0) { $ttft = [long]$sw.ElapsedMilliseconds }
      $answer = [string]($answer + [string]$ev.text)
      if ($clauseMs -lt 0) {
        $words = [int](($answer.Trim() -split "\s+").Count)
        if ($words -ge 6) { $clauseMs = [long]$sw.ElapsedMilliseconds }
      }
    }
    if ($null -ne $ev.answer) { $answer = [string]$ev.answer }
  }
  $reader.Close(); $resp.Close()
  $sw.Stop()
  if ($clauseMs -lt 0) { $clauseMs = [long]$sw.ElapsedMilliseconds }
  return @{ Ttft = [long]$ttft; Clause = [long]$clauseMs; Complete = [long]$sw.ElapsedMilliseconds; Answer = [string]$answer.Trim() }
}

# warmup: gateway text + vision generation, excluded from stats
try {
  $null = Invoke-AskStream "Hey Jarvis, say ready in one short sentence." ""
  $null = Invoke-AskStream "Read the label exactly. One line." (Img "READY 42" 36)
  Write-Host "Warmup done (text + vision)."
} catch { Write-Host "Warmup failed: $($_.Exception.Message)" }

$totalSec = [double]($Hours * 3600)
$warmEnd = [double][Math]::Min(600, $totalSec * 0.15)
$revEnd = [double][Math]::Min(1800, $totalSec * 0.40)
$started = Get-Date
Write-Host "FEATURE stress started $($started.ToString('HH:mm:ss')) seed $Seed hours $Hours log $Log Ctrl+C stops."
Write-Host "20 features round-robin. Ramp: warm 2000ms, rev 1000ms, full 500ms."
"ts,phase,feature,probe,ok,correct,ttft_ms,clause_ms,complete_ms,extra_ms,shape_ok,expected,prompt,answer" | Out-File $Log -Encoding ascii

$asks = 0; $fails = 0; $correct = 0
$ttftList = New-Object System.Collections.Generic.List[long]
$completeList = New-Object System.Collections.Generic.List[long]
$featStats = @{}
$phase = ""

while (([double]((Get-Date) - $started).TotalSeconds) -lt $totalSec) {
  $elapsed = [double]((Get-Date) - $started).TotalSeconds
  $pacing = 500; $newPhase = "full"
  if ($elapsed -lt $warmEnd) { $pacing = 2000; $newPhase = "warm" }
  elseif ($elapsed -lt $revEnd) { $pacing = 1000; $newPhase = "rev" }
  if ($newPhase -ne $phase) {
    $phase = [string]$newPhase
    Write-Host "$(Get-Date -Format HH:mm:ss) PHASE $phase pacing ${pacing}ms"
  }

  $case = New-FeatureCase $asks $true
  if ($null -eq $case -or [string]::IsNullOrEmpty([string]$case.Prompt)) { continue }
  $asks++

  $ok = 0; $corr = 0; $ttft = [long]-1; $clause = [long]-1; $complete = [long]-1
  $extraMs = [long]-1; $shapeOk = -1; $answer = ""
  try {
    $imgB64 = ""
    if ([bool]$case.Vision) {
      $gsw = [Diagnostics.Stopwatch]::StartNew()
      $imgB64 = Img ([string]$case.ImgText) 36
      $gsw.Stop()
      $extraMs = [long]$gsw.ElapsedMilliseconds
    }
    $r = Invoke-AskStream ([string]$case.Prompt) $imgB64
    $ttft = [long]$r.Ttft; $clause = [long]$r.Clause; $complete = [long]$r.Complete; $answer = [string]$r.Answer
    if ($answer.Length -gt 0 -and $ttft -ge 0) { $ok = 1 } else { $fails++ }
    if ($answer.ToLowerInvariant().Contains([string]$case.Expected)) { $corr = 1 }
    if ([string]$case.Feature -eq "ble-lua-card") {
      $shapeOk = 0
      if ($answer.Length -le 26) { $shapeOk = 1 }
    }
    if ([string]$case.Feature -eq "teleprompter") {
      $shapeOk = 0
      if ($answer.Length -le 40) { $shapeOk = 1 }
    }
    if ([bool]$case.Memory) {
      $msw = [Diagnostics.Stopwatch]::StartNew()
      $code = [string]$case.Expected
      $memBody = @{ title = "feature-stress"; body = "code $code"; tags = @("feature-stress") } | ConvertTo-Json -Compress
      $null = Invoke-RestMethod "$Gateway/v1/halo/memory" -Method Post -Headers $gh -ContentType "application/json" -Body $memBody -TimeoutSec 30
      $recall = Invoke-RestMethod "$Gateway/v1/halo/memory?q=$code" -Method Get -Headers $gh -TimeoutSec 30
      $recallText = [string]($recall | ConvertTo-Json -Depth 4 -Compress)
      $msw.Stop()
      $extraMs = [long]$msw.ElapsedMilliseconds
      if (-not $recallText.Contains($code)) { $corr = 0 }
    }
    if ([bool]$case.Status) {
      $ssw = [Diagnostics.Stopwatch]::StartNew()
      $null = Invoke-RestMethod "$Gateway/v1/halo/status" -Method Get -Headers $gh -TimeoutSec 30
      $ssw.Stop()
      $extraMs = [long]$ssw.ElapsedMilliseconds
    }
  } catch { $fails++; $answer = [string]$_.Exception.Message }
  $correct += $corr

  $slug = [string]$case.Feature
  if (-not $featStats.ContainsKey($slug)) { $featStats[$slug] = "0|0|0" }
  $sp = [string[]]([string]$featStats[$slug]).Split("|")
  $nAsk = [int]([int]$sp[0] + 1)
  $nCorr = [int]([int]$sp[1] + $corr)
  $nOk = [int]([int]$sp[2] + $ok)
  $featStats[$slug] = [string]("$nAsk|$nCorr|$nOk")

  if ($ok -eq 1) { $ttftList.Add($ttft); $completeList.Add($complete) }
  $ts = [string](Get-Date -Format "yyyy-MM-ddTHH:mm:ss")
  $row = "$ts,$phase,$slug,$([string]$case.Probe),$ok,$corr,$ttft,$clause,$complete,$extraMs,$shapeOk,`"$(CsvEsc ([string]$case.Expected))`",`"$(CsvEsc ([string]$case.Prompt))`",`"$(CsvEsc $answer)`""
  $row | Out-File $Log -Append -Encoding ascii

  if (($asks % 60) -eq 0) {
    $gpu = ""
    try { $gpu = [string](nvidia-smi --query-gpu=temperature.gpu,power.draw,memory.used --format=csv,noheader) } catch { $gpu = "n/a" }
    $acc = [double]0
    if ($asks -gt 0) { $acc = [double](100.0 * $correct / $asks) }
    Write-Host "$(Get-Date -Format HH:mm:ss) phase $phase asks $asks fails $fails accuracy $([Math]::Round($acc,1))% ttft p50 $(Pct $ttftList 0.5)ms p95 $(Pct $ttftList 0.95)ms complete p50 $(Pct $completeList 0.5)ms p95 $(Pct $completeList 0.95)ms GPU $gpu"
  }
  Start-Sleep -Milliseconds $pacing
}

$gpu = ""
try { $gpu = [string](nvidia-smi --query-gpu=temperature.gpu,power.draw,memory.used --format=csv,noheader) } catch { $gpu = "n/a" }
$acc = [double]0
if ($asks -gt 0) { $acc = [double](100.0 * $correct / $asks) }
Write-Host "DONE asks $asks fails $fails accuracy $([Math]::Round($acc,1))%"
Write-Host " ttft     p50 $(Pct $ttftList 0.5)ms p95 $(Pct $ttftList 0.95)ms"
Write-Host " complete p50 $(Pct $completeList 0.5)ms p95 $(Pct $completeList 0.95)ms"
Write-Host " per-feature (correct/asks = accuracy, ok):"
foreach ($slug in $featureSlugs) {
  if ($featStats.ContainsKey([string]$slug)) {
    $sp = [string[]]([string]$featStats[[string]$slug]).Split("|")
    $nAsk = [int]$sp[0]; $nCorr = [int]$sp[1]; $nOk = [int]$sp[2]
    $pct = [double]0
    if ($nAsk -gt 0) { $pct = [double](100.0 * $nCorr / $nAsk) }
    Write-Host "  $slug : $nCorr/$nAsk = $([Math]::Round($pct,1))% ok $nOk"
  } else {
    Write-Host "  $slug : MISSING - harness failure, publish it"
  }
}
Write-Host " GPU $gpu"
Write-Host "Log: $Log"
Write-Host "Next: speed test re-score (TTFT / tok/s / tokens-per-Wh vs anchors)."
