# Hey Jarvis voice stress v2: 1 hour, slow ramp, millisecond stage timing,
# rotating ALL 20 audited Halo features round-robin (one per ask).
# Feature list credit: Brilliant Labs, TheStage AI, Halo community
# (docs/HALO-FUNCTIONALITY-AUDIT.md, docs/FEATURE-STRESS.md).
# Sequence: 24h pinnacle -> this 1h voice+features -> feature stress
# proof -> speed test re-score. Never overlap, never train during.
# Run AFTER the 24h pinnacle stress finishes (shared 6 GB GPU).
#   powershell -ExecutionPolicy Bypass -File .\stress-voice-1h.ps1 -Hours 0.25
#   powershell -ExecutionPolicy Bypass -File .\stress-voice-1h.ps1 -Hours 1
#
# What is MEASURED on the Acer: wake-phrase matcher processing, endpoint
# detector processing, gateway stream TTFT, first-clause time, complete
# time, Windows SAPI TTS start/speak/stop (barge-in) as a TTS proxy,
# false-wake rejection, GPU temp/power/VRAM.
# What is NOT measured here: iPhone/Halo microphone, BLE, Apple STT/TTS.
# Those stages stay BUDGET in docs/LATENCY-MS.md until hardware proof.
# proxy_total_ms = endpoint silence + TTFT + clause delta + TTS-start delta.
# Robustness: no nested arrays, no computed values in @(...) literals,
# explicit casts, null guards. Lessons from pinnacle v1 failures.
param(
  [double]$Hours = 1,
  [int]$Seed = 0,
  [string]$Log = "D:\halo-voice-stress.csv",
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

# --- wake matcher: same phrases as wake_word.dart / WakeWord.swift ---
$wakePhrases = [string[]]@("hey jarvis","hi jarvis","ok jarvis","jarvis suno","jarvis sambhal")
$falsePhrases = [string[]]@("hey there","jarvis is a movie","ok google","hey siri","the jarvis effect","hey harvest")
function Test-Wake([string]$partial) {
  $p = [string]$partial.ToLowerInvariant()
  foreach ($phrase in $wakePhrases) {
    if ($p.Contains([string]$phrase)) { return $true }
  }
  return $false
}

# --- Windows SAPI TTS proxy (Acer only; phone TTS is separate proof) ---
$ttsOk = $false
$synth = $null
try {
  Add-Type -AssemblyName System.Speech
  $synth = New-Object System.Speech.Synthesis.SpeechSynthesizer
  $synth.Rate = 2
  $synth.Volume = 0
  $ttsOk = $true
} catch { $ttsOk = $false }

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

function Invoke-AskStream([string]$prompt) {
  $bodyObj = @{ prompt = $prompt; mode = "voice" }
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

# warmup: gateway + TTS engine, excluded from stats
try {
  $null = Invoke-AskStream "Hey Jarvis, say ready in one short sentence."
  if ($ttsOk) { $synth.Speak("Ready.") }
  Write-Host "Warmup done. TTS proxy: $ttsOk"
} catch { Write-Host "Warmup failed: $($_.Exception.Message)" }

$totalSec = [double]($Hours * 3600)
$warmEnd = [double][Math]::Min(600, $totalSec * 0.15)
$revEnd = [double][Math]::Min(1800, $totalSec * 0.40)
$started = Get-Date
Write-Host "VOICE stress started $($started.ToString('HH:mm:ss')) seed $Seed hours $Hours log $Log Ctrl+C stops."
Write-Host "Ramp: warm 3000ms endpoint400, rev 2000ms endpoint300, full 1200ms endpoint250 + barge-in."
"ts,phase,feature,probe,ok,correct,wake_match_ms,endpoint_ms,ttft_ms,clause_ms,tts_start_ms,speak_ms,stop_ms,proxy_total_ms,complete_ms,false_wake,expected,prompt,answer" | Out-File $Log -Encoding ascii

$asks = 0; $fails = 0; $correct = 0; $falseWakes = 0
$wakeList = New-Object System.Collections.Generic.List[long]
$ttftList = New-Object System.Collections.Generic.List[long]
$clauseList = New-Object System.Collections.Generic.List[long]
$ttsList = New-Object System.Collections.Generic.List[long]
$stopList = New-Object System.Collections.Generic.List[long]
$proxyList = New-Object System.Collections.Generic.List[long]
$phase = ""
$featStats = @{}

while (([double]((Get-Date) - $started).TotalSeconds) -lt $totalSec) {
  $elapsed = [double]((Get-Date) - $started).TotalSeconds
  $pacing = 1200; $endpoint = 250; $newPhase = "full"
  if ($elapsed -lt $warmEnd) { $pacing = 3000; $endpoint = 400; $newPhase = "warm" }
  elseif ($elapsed -lt $revEnd) { $pacing = 2000; $endpoint = 300; $newPhase = "rev" }
  if ($newPhase -ne $phase) {
    $phase = [string]$newPhase
    Write-Host "$(Get-Date -Format HH:mm:ss) PHASE $phase pacing ${pacing}ms endpoint ${endpoint}ms"
  }

  $case = New-FeatureCase $asks $false
  if ($null -eq $case -or [string]::IsNullOrEmpty([string]$case.Prompt)) { continue }
  $asks++

  # wake matcher over streaming partials + false-wake probe
  $wsw = [Diagnostics.Stopwatch]::StartNew()
  $partials = [string[]]@("hey", "hey jar", "hey jarvis", [string]$case.Prompt)
  $triggered = $false
  foreach ($partial in $partials) { if (Test-Wake $partial) { $triggered = $true } }
  $wsw.Stop()
  $wakeMs = [long]$wsw.ElapsedMilliseconds
  $falseWake = 0
  if (Test-Wake (PickStr $falsePhrases)) { $falseWake = 1; $falseWakes++ }
  if (-not $triggered) { $fails++ }

  $ok = 0; $corr = 0; $ttft = [long]-1; $clause = [long]-1; $complete = [long]-1
  $ttsStart = [long]-1; $speakMs = [long]-1; $stopMs = [long]-1; $answer = ""
  try {
    $r = Invoke-AskStream ([string]$case.Prompt)
    $ttft = [long]$r.Ttft; $clause = [long]$r.Clause; $complete = [long]$r.Complete; $answer = [string]$r.Answer
    if ($answer.Length -gt 0 -and $ttft -ge 0) { $ok = 1 } else { $fails++ }
    if ($answer.ToLowerInvariant().Contains([string]$case.Expected)) { $corr = 1; $correct++ }
  } catch { $fails++; $answer = [string]$_.Exception.Message }

  if ($ttsOk -and $ok -eq 1) {
    try {
      $clauseText = [string]$answer
      if ($clauseText.Length -gt 80) { $clauseText = [string]$clauseText.Substring(0, 80) }
      $tsw = [Diagnostics.Stopwatch]::StartNew()
      $synth.SpeakAsync($clauseText) | Out-Null
      $ttsStart = [long]$tsw.ElapsedMilliseconds
      # barge-in probe every 10th ask in full phase: stop mid-speech
      if ($phase -eq "full" -and ($asks % 10) -eq 0) {
        Start-Sleep -Milliseconds 300
        $ssw = [Diagnostics.Stopwatch]::StartNew()
        $synth.SpeakAsyncCancelAll()
        while ($synth.State -eq [System.Speech.Synthesis.SynthesizerState]::Speaking) {
          if ($ssw.ElapsedMilliseconds -gt 2000) { break }
          Start-Sleep -Milliseconds 5
        }
        $ssw.Stop()
        $stopMs = [long]$ssw.ElapsedMilliseconds
        $stopList.Add($stopMs)
      } else {
        while ($synth.State -eq [System.Speech.Synthesis.SynthesizerState]::Speaking) {
          if ($tsw.ElapsedMilliseconds -gt 15000) { $synth.SpeakAsyncCancelAll(); break }
          Start-Sleep -Milliseconds 10
        }
      }
      $tsw.Stop()
      $speakMs = [long]$tsw.ElapsedMilliseconds
    } catch { $ttsStart = [long]-1 }
  }

  $slug = [string]$case.Feature
  if (-not $featStats.ContainsKey($slug)) { $featStats[$slug] = "0|0|0" }
  $sp = [string[]]([string]$featStats[$slug]).Split("|")
  $nAsk = [int]([int]$sp[0] + 1)
  $nCorr = [int]([int]$sp[1] + $corr)
  $nOk = [int]([int]$sp[2] + $ok)
  $featStats[$slug] = [string]("$nAsk|$nCorr|$nOk")

  $proxy = [long]-1
  if ($ok -eq 1 -and $clause -ge 0) {
    $ttsDelta = [long]0
    if ($ttsStart -gt 0) { $ttsDelta = [long]$ttsStart }
    $proxy = [long]($endpoint + $clause + $ttsDelta)
    $wakeList.Add($wakeMs); $ttftList.Add($ttft); $clauseList.Add($clause); $proxyList.Add($proxy)
    if ($ttsStart -ge 0) { $ttsList.Add($ttsStart) }
  }

  $ts = [string](Get-Date -Format "yyyy-MM-ddTHH:mm:ss")
  $row = "$ts,$phase,$([string]$case.Feature),$([string]$case.Probe),$ok,$corr,$wakeMs,$endpoint,$ttft,$clause,$ttsStart,$speakMs,$stopMs,$proxy,$complete,$falseWake,`"$(CsvEsc ([string]$case.Expected))`",`"$(CsvEsc ([string]$case.Prompt))`",`"$(CsvEsc $answer)`""
  $row | Out-File $Log -Append -Encoding ascii

  if (($asks % 60) -eq 0) {
    $gpu = ""
    try { $gpu = [string](nvidia-smi --query-gpu=temperature.gpu,power.draw,memory.used --format=csv,noheader) } catch { $gpu = "n/a" }
    $acc = [double]0
    if ($asks -gt 0) { $acc = [double](100.0 * $correct / $asks) }
    Write-Host "$(Get-Date -Format HH:mm:ss) phase $phase asks $asks fails $fails accuracy $([Math]::Round($acc,1))% ttft p50 $(Pct $ttftList 0.5)ms p95 $(Pct $ttftList 0.95)ms proxy p50 $(Pct $proxyList 0.5)ms p95 $(Pct $proxyList 0.95)ms stop p95 $(Pct $stopList 0.95)ms GPU $gpu"
  }
  Start-Sleep -Milliseconds $pacing
}

$gpu = ""
try { $gpu = [string](nvidia-smi --query-gpu=temperature.gpu,power.draw,memory.used --format=csv,noheader) } catch { $gpu = "n/a" }
$acc = [double]0
if ($asks -gt 0) { $acc = [double](100.0 * $correct / $asks) }
Write-Host "DONE asks $asks fails $fails accuracy $([Math]::Round($acc,1))% false-wakes $falseWakes"
Write-Host " wake-match p50 $(Pct $wakeList 0.5)ms p95 $(Pct $wakeList 0.95)ms"
Write-Host " ttft       p50 $(Pct $ttftList 0.5)ms p95 $(Pct $ttftList 0.95)ms"
Write-Host " clause     p50 $(Pct $clauseList 0.5)ms p95 $(Pct $clauseList 0.95)ms"
Write-Host " tts-start  p50 $(Pct $ttsList 0.5)ms p95 $(Pct $ttsList 0.95)ms"
Write-Host " stop       p50 $(Pct $stopList 0.5)ms p95 $(Pct $stopList 0.95)ms"
Write-Host " proxy-total p50 $(Pct $proxyList 0.5)ms p95 $(Pct $proxyList 0.95)ms (endpoint+clause+tts-start, Acer proxy)"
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
Write-Host "Next: feature stress proof, then speed test re-score."
Write-Host "Log: $Log"
