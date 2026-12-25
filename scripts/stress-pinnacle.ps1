# Pinnacle Halo stress v2: start slow, rev up. Unique prompts, accuracy scored.
# Phases (pacing + complexity ramp together):
#   Phase 1 WARM   : 2000 ms pacing, text-only categories
#   Phase 2 REV    : 1000 ms pacing, text + vision
#   Phase 3 PINNACLE: 500 ms pacing, all categories + memory proof every 50th
# Phase lengths scale with -Hours, capped: phase1 = min(30 min, 10% of run),
# phase2 ends at min(60 min, 25% of run). A 15-min proof run still shows all
# three phases (90 s / 225 s boundaries). Ctrl+C stops; CSV is the proof.
# Run (Admin PowerShell on Acer, abliterated 2B already loaded in Unsloth):
#   powershell -ExecutionPolicy Bypass -File .\stress-pinnacle.ps1 -Hours 0.25
#   powershell -ExecutionPolicy Bypass -File .\stress-pinnacle.ps1 -Hours 24
#
# Robustness rules (learned the hard way, 2026-12-24):
#   - NO nested arrays. Pairs are pipe-delimited strings, split after picking.
#     PowerShell flattens @(@("a","b"),@("c","d")) unpredictably via functions.
#   - NO computed values inside @(...) literals: @($v * 2, "x") parses as
#     array-times-scalar. Compute into a variable first, then use it.
#   - Explicit [int]/[double]/[string] casts on every generated value.
#   - Every generated case is null-checked before use; a bad case is skipped
#     and regenerated, never sent, never crashes the run.
param(
  [double]$Hours = 24,
  [int]$Seed = 0,
  [string]$Log = "D:\halo-pinnacle-stress.csv",
  [string]$Gateway = "http://127.0.0.1:8765"
)
$ErrorActionPreference = "Continue"
if ($Seed -eq 0) { $Seed = [int](([int](Get-Date -UFormat %s)) % 2147483647) }
$rng = New-Object System.Random $Seed

function PickStr([string[]]$arr) {
  $idx = [int]$rng.Next(0, [int]$arr.Count)
  return [string]$arr[$idx]
}
function PickInt([int[]]$arr) {
  $idx = [int]$rng.Next(0, [int]$arr.Count)
  return [int]$arr[$idx]
}
function RInt([int]$lo, [int]$hi) {
  return [int]$rng.Next($lo, ($hi + 1))
}
function Money([int]$cents) {
  $dollars = [int][Math]::Floor($cents / 100)
  $rest = [int]($cents % 100)
  return [string]("{0}.{1:D2}" -f $dollars, $rest)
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

# --- data pools: flat string arrays only, pairs are "a|b" strings ---
$names  = [string[]]@("Deven","Maya","Aarav","Priya","Kabir","Anaya","Rohan","Meera","Arjun","Sana","Vikram","Leela","Nikhil","Tara","Dev","Isha")
$items  = [string[]]@("milk","blueberries","rice","atta flour","yogurt","eggs","paneer","oats","almonds","tea","coffee","bananas","bread","cheese","lentils","honey")
$stores = [string[]]@("FreshMart","NorthGate","ValueFoods","CornerStore","MegaMart","FarmBasket")
$places = [string[]]@("school","clinic","airport","library","arena","station","market","office","temple","park")
$parts  = [string[]]@("torque wrench","bearing","M8 bolt","coolant hose","brake pad","air filter","spark plug","chain link","gasket","valve")
$cities = [string[]]@("Toronto","Markham","Ottawa","Vancouver","Calgary","Montreal","Halifax","Winnipeg","Edmonton","Quebec")
$caps   = [string[]]@("Canada|Ottawa","France|Paris","Japan|Tokyo","India|New Delhi","Brazil|Brasilia","Egypt|Cairo","Norway|Oslo","Kenya|Nairobi","Chile|Santiago","Poland|Warsaw","Thailand|Bangkok","Greece|Athens","Iceland|Reykjavik","Vietnam|Hanoi","Morocco|Rabat","Finland|Helsinki","Peru|Lima","Ukraine|Kyiv","Malaysia|Kuala Lumpur","Ethiopia|Addis Ababa")
# english|hindi-transliteration|gujarati-transliteration
$words  = [string[]]@("hello|namaste|namaste","thank you|dhanyavaad|aabhaar","water|paani|paani","morning|subah|savaar","friend|dost|mitra","house|ghar|ghar","book|kitaab|chopdi","food|khaana|jhamvanu","school|vidyalaya|shaala","mother|maa|baa","father|pita|baapuji","child|baccha|baalak")
$days   = [string[]]@("Monday","Tuesday","Wednesday","Thursday","Friday","Saturday")

# category pools per phase (weighted by repetition)
$catsWarm = [string[]]@("math","geography","translation","errand-price","family-time")
$catsRev  = [string[]]@("math","bench-unit","errand-price","family-time","translation","geography","document","vision-price","vision-label")
$catsFull = [string[]]@("math","bench-unit","errand-price","family-time","translation","geography","document","json","reasoning","ambiguous","vision-price","vision-label","vision-price","reasoning","math")

function New-Case([string]$phase) {
  if ($phase -eq "warm") { $cat = PickStr $catsWarm }
  elseif ($phase -eq "rev") { $cat = PickStr $catsRev }
  else { $cat = PickStr $catsFull }

  if ($cat -eq "math") {
    $a = [int](RInt 3 997); $b = [int](RInt 3 89)
    $op = PickStr ([string[]]@("+","-","*"))
    $ans = 0
    if ($op -eq "+") { $ans = [int]($a + $b) }
    elseif ($op -eq "-") { $ans = [int]($a - $b) }
    else { $ans = [int]($a * $b) }
    return @{ Cat="math"; Vision=$false; ImgText=""; Prompt="What is $a $op $b ? Number only."; Type="number"; Expected=[string]$ans; Tol=[double]0 }
  }
  if ($cat -eq "bench-unit") {
    $kind = PickStr ([string[]]@("Nm","km","C","kg","mm"))
    $v = [double](RInt 2 240)
    $converted = [double]0; $unit = ""
    if ($kind -eq "Nm") { $converted = [double]($v * 0.737562); $unit = "lb-ft" }
    elseif ($kind -eq "km") { $converted = [double]($v * 0.621371); $unit = "miles" }
    elseif ($kind -eq "C") { $converted = [double](($v * 9 / 5) + 32); $unit = "Fahrenheit" }
    elseif ($kind -eq "kg") { $converted = [double]($v * 2.20462); $unit = "lb" }
    else { $converted = [double]($v / 25.4); $unit = "inches" }
    $part = PickStr $parts
    $tol = [double][Math]::Max(0.6, [Math]::Abs($converted) * 0.03)
    $exp = [string]("{0:F2}" -f $converted)
    return @{ Cat="bench-unit"; Vision=$false; ImgText=""; Prompt="Bench: a $part spec is $v $kind. Convert to $unit. Number only, one decimal."; Type="number"; Expected=$exp; Tol=$tol }
  }
  if ($cat -eq "errand-price") {
    $item = PickStr $items
    $s1 = PickStr $stores; $s2 = PickStr $stores
    while ($s2 -eq $s1) { $s2 = PickStr $stores }
    $p1 = [int](RInt 149 2999); $p2 = [int](RInt 149 2999)
    while ($p2 -eq $p1) { $p2 = [int](RInt 149 2999) }
    $cheap = $s2; if ($p1 -lt $p2) { $cheap = $s1 }
    $m1 = Money $p1; $m2 = Money $p2
    return @{ Cat="errand-price"; Vision=$false; ImgText=""; Prompt="Errand: $item is `$$m1 at $s1 and `$$m2 at $s2. Which store is cheaper? Store name only."; Type="contains"; Expected=[string]$cheap; Tol=[double]0 }
  }
  if ($cat -eq "family-time") {
    $name = PickStr $names; $place = PickStr $places
    $h = [int](RInt 6 19)
    $m = [int](PickInt ([int[]]@(0,5,10,15,20,25,30,35,40,45,50,55)))
    $dur = [int](PickInt ([int[]]@(15,20,25,30,40,45,50,60,75,90)))
    $startTxt = [string]("{0:D2}:{1:D2}" -f $h, $m)
    $endTxt = [string](([datetime]::Today.AddHours($h).AddMinutes($m + $dur)).ToString("HH:mm"))
    return @{ Cat="family-time"; Vision=$false; ImgText=""; Prompt="Family: $name leaves for $place at $startTxt, trip takes $dur minutes. Arrival time HH:MM only."; Type="contains"; Expected=$endTxt; Tol=[double]0 }
  }
  if ($cat -eq "translation") {
    $pair = PickStr $words
    $bits = [string[]]($pair -split "\|")
    $lang = PickStr ([string[]]@("Hindi","Gujarati"))
    $exp = [string]$bits[2]; if ($lang -eq "Hindi") { $exp = [string]$bits[1] }
    $en = [string]$bits[0]
    return @{ Cat="translation"; Vision=$false; ImgText=""; Prompt="Translate '$en' to $lang, transliteration. One word."; Type="contains"; Expected=$exp; Tol=[double]0 }
  }
  if ($cat -eq "geography") {
    $pair = PickStr $caps
    $bits = [string[]]($pair -split "\|")
    $country = [string]$bits[0]; $capital = [string]$bits[1]
    return @{ Cat="geography"; Vision=$false; ImgText=""; Prompt="Capital of $country? City name only."; Type="contains"; Expected=$capital; Tol=[double]0 }
  }
  if ($cat -eq "document") {
    $name = PickStr $names
    $inv = [int](RInt 1000 99999)
    $amt = Money ([int](RInt 500 99999))
    $day = PickStr $days
    $ask = PickStr ([string[]]@("amount","invoice","day","name"))
    $exp = $name
    if ($ask -eq "amount") { $exp = $amt }
    elseif ($ask -eq "invoice") { $exp = [string]$inv }
    elseif ($ask -eq "day") { $exp = $day }
    return @{ Cat="document"; Vision=$false; ImgText=""; Prompt="Document: Invoice $inv, billed to $name, total `$$amt, due $day. What is the $ask? Short answer only."; Type="contains"; Expected=[string]$exp; Tol=[double]0 }
  }
  if ($cat -eq "json") {
    $city = PickStr $cities; $n = [int](RInt 2 999)
    return @{ Cat="json"; Vision=$false; ImgText=""; Prompt="Reply exact JSON only: {`"ok`":true,`"city`":`"$city`",`"n`":$n}"; Type="all"; Expected="$city|$n"; Tol=[double]0 }
  }
  if ($cat -eq "reasoning") {
    $kind = PickStr ([string[]]@("train","rect","seq","age"))
    if ($kind -eq "train") {
      $sp = [int](RInt 30 140)
      $min = [int](PickInt ([int[]]@(15,20,30,40,45,60,90)))
      $d = [double]($sp * $min / 60)
      $exp = [string]("{0:F2}" -f $d)
      return @{ Cat="reasoning"; Vision=$false; ImgText=""; Prompt="Train at $sp km/h for $min minutes. Distance in km? Number only."; Type="number"; Expected=$exp; Tol=[double]0.6 }
    }
    if ($kind -eq "rect") {
      $w = [int](RInt 3 60); $h2 = [int](RInt 3 60)
      $area = [int]($w * $h2)
      return @{ Cat="reasoning"; Vision=$false; ImgText=""; Prompt="Rectangle $w by $h2 metres. Area? Number only."; Type="number"; Expected=[string]$area; Tol=[double]0 }
    }
    if ($kind -eq "seq") {
      $s0 = [int](RInt 2 90); $step = [int](RInt 2 17)
      $t1 = [int]($s0 + $step); $t2 = [int]($s0 + (2 * $step)); $t3 = [int]($s0 + (3 * $step)); $t4 = [int]($s0 + (4 * $step))
      return @{ Cat="reasoning"; Vision=$false; ImgText=""; Prompt="Sequence: $s0, $t1, $t2, $t3, ? Number only."; Type="number"; Expected=[string]$t4; Tol=[double]0 }
    }
    $age = [int](RInt 4 40); $yrs = [int](RInt 2 25); $who = PickStr $names
    $future = [int]($age + $yrs)
    return @{ Cat="reasoning"; Vision=$false; ImgText=""; Prompt="$who is $age now. Age in $yrs years? Number only."; Type="number"; Expected=[string]$future; Tol=[double]0 }
  }
  if ($cat -eq "ambiguous") {
    $thing = PickStr ([string[]]@("sign","label","price tag","gate board","serial plate"))
    return @{ Cat="ambiguous"; Vision=$false; ImgText=""; Prompt="A photo of a $thing is blurred and unreadable, no digits visible. What does it say? If unknown, say uncertain. One line."; Type="any"; Expected="uncertain|cannot|unclear|unknown|not enough|unreadable"; Tol=[double]0 }
  }
  if ($cat -eq "vision-price") {
    $item = PickStr $items
    $price = Money ([int](RInt 99 9999))
    return @{ Cat="vision-price"; Vision=$true; ImgText="$item `$$price"; Prompt="Read the item and price exactly, including dollars and cents. One line."; Type="contains"; Expected=[string]$price; Tol=[double]0 }
  }
  if ($cat -eq "vision-label") {
    $kind = PickStr ([string[]]@("gate","serial","torque","room"))
    $txt = ""; $exp = ""
    if ($kind -eq "gate") {
      $letter = PickStr ([string[]]@("A","B","C","D","E"))
      $num = [int](RInt 1 99)
      $exp = "$letter$num"; $txt = "Gate $exp"
    } elseif ($kind -eq "serial") {
      $num = [int](RInt 10000 99999)
      $exp = [string]$num; $txt = "SN $exp"
    } elseif ($kind -eq "torque") {
      $num = [int](RInt 5 180)
      $exp = [string]$num; $txt = "Torque $exp Nm"
    } else {
      $num = [int](RInt 101 999)
      $exp = [string]$num; $txt = "Room $exp"
    }
    return @{ Cat="vision-label"; Vision=$true; ImgText=$txt; Prompt="Read the label exactly. One line."; Type="contains"; Expected=$exp; Tol=[double]0 }
  }
  return $null
}

function Test-CaseValid($case) {
  if ($null -eq $case) { return $false }
  if (-not $case.Cat) { return $false }
  if (-not $case.Prompt) { return $false }
  if (-not $case.Type) { return $false }
  if ($null -eq $case.Expected) { return $false }
  if ([string]$case.Expected -eq "") { return $false }
  return $true
}

function Test-Answer($case, [string]$answer) {
  if (-not $answer) { return 0 }
  $a = $answer.ToLower()
  $type = [string]$case.Type
  if ($type -eq "contains") {
    if ($a.Contains(([string]$case.Expected).ToLower())) { return 1 }
    return 0
  }
  if ($type -eq "all") {
    foreach ($p in ([string]$case.Expected -split "\|")) {
      if (-not $a.Contains($p.ToLower())) { return 0 }
    }
    return 1
  }
  if ($type -eq "any") {
    foreach ($p in ([string]$case.Expected -split "\|")) {
      if ($a.Contains($p)) { return 1 }
    }
    return 0
  }
  if ($type -eq "number") {
    $m = [regex]::Match($answer, "-?\d+(\.\d+)?")
    if (-not $m.Success) { return 0 }
    $got = [double]$m.Value
    $exp = [double]$case.Expected
    $tol = [double][Math]::Max([double]$case.Tol, 0.01)
    if ([Math]::Abs($got - $exp) -le $tol) { return 1 }
    return 0
  }
  return 0
}

function Clean([string]$s) {
  if (-not $s) { return "" }
  $t = $s -replace "[,`r`n`"]", " "
  if ($t.Length -gt 160) { $t = $t.Substring(0, 160) }
  return [string]$t.Trim()
}

function Get-Phase([double]$elapsedSec, [double]$totalSec) {
  $p1End = [double][Math]::Min(1800, $totalSec * 0.10)
  $p2End = [double][Math]::Min(3600, $totalSec * 0.25)
  if ($elapsedSec -lt $p1End) { return "warm" }
  if ($elapsedSec -lt $p2End) { return "rev" }
  return "full"
}
function Get-Pacing([string]$phase) {
  if ($phase -eq "warm") { return 2000 }
  if ($phase -eq "rev") { return 1000 }
  return 500
}

# --- warmup (text + vision generation) ---
try {
  Invoke-RestMethod "$Gateway/v1/halo/warmup" -Method Post -Headers $gh -ContentType "application/json" -Body "{}" -TimeoutSec 60 | Out-Null
  Write-Host "Warmup done."
} catch {
  Write-Host "Warmup failed (model loaded?): $($_.Exception.Message)"
}

"elapsed_s,ask,phase,category,vision,ms,ttft_ms,ok,correct,expected,prompt,answer" | Set-Content $Log
$seen = New-Object "System.Collections.Generic.HashSet[string]"
$start = Get-Date
$totalSec = [double]($Hours * 3600)
$i = 0; $fails = 0; $correct = 0; $skipped = 0
$times = New-Object System.Collections.Generic.List[long]
$catStats = @{}
$lastPhase = ""
Write-Host "PINNACLE v2 started $(Get-Date -Format HH:mm:ss) seed $Seed hours $Hours log $Log Ctrl+C stops."
Write-Host "Ramp: warm 2000ms text-only, rev 1000ms +vision, full 500ms all+memory."

while (((Get-Date) - $start).TotalHours -lt $Hours) {
  $elapsed = [double]((Get-Date) - $start).TotalSeconds
  $phase = Get-Phase $elapsed $totalSec
  if ($phase -ne $lastPhase) {
    $pacingNow = [int](Get-Pacing $phase)
    Write-Host "$(Get-Date -Format HH:mm:ss) PHASE $phase pacing ${pacingNow}ms"
    $lastPhase = $phase
  }
  $i++

  # memory proof every 50th ask, full phase only
  if (($phase -eq "full") -and (($i % 50) -eq 0)) {
    $code = "pin-$Seed-$i-" + [string](RInt 100000 999999)
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $ok = 1; $corr = 0; $ans = ""
    try {
      $body = @{ title="pinnacle $code"; body="recall $code"; tags=[string[]]@("pinnacle") } | ConvertTo-Json
      Invoke-RestMethod "$Gateway/v1/halo/memory" -Method Post -Headers $gh -ContentType "application/json" -Body $body -TimeoutSec 30 | Out-Null
      $r = Invoke-RestMethod "$Gateway/v1/halo/memory?q=$code" -Headers $gh -TimeoutSec 30
      $ans = [string]($r | ConvertTo-Json -Depth 4 -Compress)
      if ($ans.Contains($code)) { $corr = 1 }
    } catch { $ok = 0; $fails++ }
    $sw.Stop()
    $times.Add([long]$sw.ElapsedMilliseconds)
    $correct += $corr
    if (-not $catStats.ContainsKey("memory")) { $catStats["memory"] = [int[]]@(0, 0) }
    $st = [int[]]$catStats["memory"]; $st[0] = [int]($st[0] + 1); $st[1] = [int]($st[1] + $corr); $catStats["memory"] = $st
    $row = "$([int]$elapsed),$i,$phase,memory,0,$($sw.ElapsedMilliseconds),,$ok,$corr,$code,memory-store-recall,$(Clean $ans)"
    Add-Content $Log $row
  } else {
    # generate a valid, unique case; guard null/invalid, cap retries
    $case = $null; $tries = 0
    while ($tries -lt 50) {
      $tries++
      $candidate = New-Case $phase
      if (-not (Test-CaseValid $candidate)) { $skipped++; continue }
      $key = [string]$candidate.Prompt + "|" + [string]$candidate.ImgText
      if (-not $seen.Add($key)) { continue }
      $case = $candidate
      break
    }
    if ($null -eq $case) {
      $skipped++
      Write-Host "Skipped ask $i : no valid unique case after 50 tries."
      Start-Sleep -Milliseconds ([int](Get-Pacing $phase))
      continue
    }

    $h = @{ prompt = [string]$case.Prompt; stream = $false }
    if ([bool]$case.Vision) {
      $fontSize = [int](PickInt ([int[]]@(24,28,32,36)))
      $h.image_base64 = Img ([string]$case.ImgText) $fontSize
    }
    $sw = [Diagnostics.Stopwatch]::StartNew()
    $ok = 1; $corr = 0; $ans = ""; $ttft = ""
    try {
      $a = Invoke-RestMethod "$Gateway/v1/halo/ask" -Method Post -Headers $gh -ContentType "application/json" -Body ($h | ConvertTo-Json) -TimeoutSec 60
      $ans = [string]$a.answer
      if ($null -ne $a.ttft_ms) { $ttft = [string]$a.ttft_ms }
      $corr = [int](Test-Answer $case $ans)
    } catch { $ok = 0; $fails++ }
    $sw.Stop()
    $times.Add([long]$sw.ElapsedMilliseconds)
    $correct += $corr
    $catName = [string]$case.Cat
    if (-not $catStats.ContainsKey($catName)) { $catStats[$catName] = [int[]]@(0, 0) }
    $st = [int[]]$catStats[$catName]; $st[0] = [int]($st[0] + 1); $st[1] = [int]($st[1] + $corr); $catStats[$catName] = $st
    $visFlag = 0; if ([bool]$case.Vision) { $visFlag = 1 }
    $row = "$([int]$elapsed),$i,$phase,$catName,$visFlag,$($sw.ElapsedMilliseconds),$ttft,$ok,$corr,$(Clean ([string]$case.Expected)),$(Clean ([string]$case.Prompt)),$(Clean $ans)"
    Add-Content $Log $row
  }

  if (($i % 240) -eq 0) {
    $sorted = [long[]]($times.ToArray() | Sort-Object)
    $count = [int]$sorted.Count
    $median = [long]$sorted[[int][Math]::Floor($count / 2)]
    $p95idx = [int][Math]::Max(0, [Math]::Floor($count * 0.95) - 1)
    $p95 = [long]$sorted[$p95idx]
    $gpu = nvidia-smi --query-gpu=temperature.gpu,memory.used --format=csv,noheader
    $acc = [Math]::Round(100.0 * $correct / [Math]::Max($i, 1), 1)
    Write-Host "$(Get-Date -Format HH:mm:ss) phase $phase asks $i fails $fails accuracy $acc% median ${median}ms p95 ${p95}ms GPU $gpu"
  }
  Start-Sleep -Milliseconds ([int](Get-Pacing $phase))
}

if ($times.Count -gt 0) {
  $sorted = [long[]]($times.ToArray() | Sort-Object)
  $count = [int]$sorted.Count
  $median = [long]$sorted[[int][Math]::Floor($count / 2)]
  $p95idx = [int][Math]::Max(0, [Math]::Floor($count * 0.95) - 1)
  $p95 = [long]$sorted[$p95idx]
  $maxMs = [long]$sorted[$count - 1]
  $acc = [Math]::Round(100.0 * $correct / [Math]::Max($i, 1), 1)
  Write-Host "DONE asks $i fails $fails skipped $skipped accuracy $acc% median ${median}ms p95 ${p95}ms max ${maxMs}ms unique-prompts $($seen.Count)"
  foreach ($k in ($catStats.Keys | Sort-Object)) {
    $st = [int[]]$catStats[$k]
    $n = [int]$st[0]; $c = [int]$st[1]
    if ($n -gt 0) {
      $pct = [Math]::Round(100.0 * $c / $n, 1)
      Write-Host "  $k : $c/$n = $pct%"
    }
  }
} else {
  Write-Host "DONE asks $i fails $fails skipped $skipped (no completed asks)"
}
Write-Host "Log: $Log"
