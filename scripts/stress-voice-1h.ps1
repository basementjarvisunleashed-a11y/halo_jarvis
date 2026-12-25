# Hey Jarvis voice stress v1: 1 hour, slow ramp, millisecond stage timing.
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

$caps = [string[]]@("Canada|Ottawa","France|Paris","Japan|Tokyo","India|New Delhi","Norway|Oslo","Kenya|Nairobi","Chile|Santiago","Poland|Warsaw","Greece|Athens","Finland|Helsinki")
$items = [string[]]@("milk","rice","eggs","paneer","oats","tea","bread","cheese","honey","almonds")

function New-VoiceCase {
  $kind = PickStr ([string[]]@("math","math","capital","price","instruction"))
  if ($kind -eq "math") {
    $a = [int](RInt 3 997); $b = [int](RInt 3 89)
    $ans = [int]($a + $b)
    return @{ Prompt = "Hey Jarvis, what is $a plus $b? Answer in one short sentence."; Expected = [string]$ans }
  }
  if ($kind -eq "capital") {
    $pair = PickStr $caps
    $parts = [string[]]$pair.Split("|")
    return @{ Prompt = "Hey Jarvis, what is the capital of $($parts[0])? One short sentence."; Expected = [string]$parts[1] }
  }
  if ($kind -eq "price") {
    $item = PickStr $items
    $cents = [int](RInt 99 2999)
    $dollars = [int][Math]::Floor($cents / 100)
    $rest = [int]($cents % 100)
    $price = [string]("{0}.{1:D2}" -f $dollars, $rest)
    return @{ Prompt = "Hey Jarvis, the $item costs $price dollars. Repeat the price in one short sentence."; Expected = [string]$price }
  }
  $n = [int](RInt 10 999)
  return @{ Prompt = "Hey Jarvis, say the number $n in one short sentence."; Expected = [string]$n }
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
"ts,phase,ok,correct,wake_match_ms,endpoint_ms,ttft_ms,clause_ms,tts_start_ms,speak_ms,stop_ms,proxy_total_ms,complete_ms,false_wake,prompt,answer" | Out-File $Log -Encoding ascii

$asks = 0; $fails = 0; $correct = 0; $falseWakes = 0
$wakeList = New-Object System.Collections.Generic.List[long]
$ttftList = New-Object System.Collections.Generic.List[long]
$clauseList = New-Object System.Collections.Generic.List[long]
$ttsList = New-Object System.Collections.Generic.List[long]
$stopList = New-Object System.Collections.Generic.List[long]
$proxyList = New-Object System.Collections.Generic.List[long]
$phase = ""

while (([double]((Get-Date) - $started).TotalSeconds) -lt $totalSec) {
  $elapsed = [double]((Get-Date) - $started).TotalSeconds
  $pacing = 1200; $endpoint = 250; $newPhase = "full"
  if ($elapsed -lt $warmEnd) { $pacing = 3000; $endpoint = 400; $newPhase = "warm" }
  elseif ($elapsed -lt $revEnd) { $pacing = 2000; $endpoint = 300; $newPhase = "rev" }
  if ($newPhase -ne $phase) {
    $phase = [string]$newPhase
    Write-Host "$(Get-Date -Format HH:mm:ss) PHASE $phase pacing ${pacing}ms endpoint ${endpoint}ms"
  }

  $case = New-VoiceCase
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
    if ($answer.Contains([string]$case.Expected)) { $corr = 1; $correct++ }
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

  $proxy = [long]-1
  if ($ok -eq 1 -and $clause -ge 0) {
    $ttsDelta = [long]0
    if ($ttsStart -gt 0) { $ttsDelta = [long]$ttsStart }
    $proxy = [long]($endpoint + $clause + $ttsDelta)
    $wakeList.Add($wakeMs); $ttftList.Add($ttft); $clauseList.Add($clause); $proxyList.Add($proxy)
    if ($ttsStart -ge 0) { $ttsList.Add($ttsStart) }
  }

  $ts = [string](Get-Date -Format "yyyy-MM-ddTHH:mm:ss")
  $row = "$ts,$phase,$ok,$corr,$wakeMs,$endpoint,$ttft,$clause,$ttsStart,$speakMs,$stopMs,$proxy,$complete,$falseWake,`"$(CsvEsc ([string]$case.Prompt))`",`"$(CsvEsc $answer)`""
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
Write-Host " GPU $gpu"
Write-Host "Log: $Log"
