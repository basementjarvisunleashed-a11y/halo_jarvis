# Pinnacle Halo stress: combinatorial unique prompts + accuracy scoring.
# No fixed rotation. Every prompt is generated, de-duplicated in-run, and
# scored against a known expected answer. Ctrl+C stops; CSV is the proof.
# Run (Admin PowerShell on Acer, model already loaded in Unsloth):
#   powershell -ExecutionPolicy Bypass -File .\stress-pinnacle.ps1 -Hours 24
param(
  [double]$Hours = 24,
  [int]$PacingMs = 500,
  [int]$Seed = 0,
  [string]$Log = "D:\halo-pinnacle-stress.csv",
  [string]$Gateway = "http://127.0.0.1:8765"
)
$ErrorActionPreference = "Continue"
if ($Seed -eq 0) { $Seed = [int](Get-Date -UFormat %s) % 2147483647 }
$rng = New-Object System.Random $Seed
function Pick($arr) { $a=@($arr); return $a[$rng.Next(0, $a.Count)] }
function RInt($lo, $hi) { return [int]$rng.Next([int]$lo, [int]$hi + 1) }
function Money($cents) { return ("{0}.{1:D2}" -f [int][Math]::Floor($cents / 100), ($cents % 100)) }

# --- bridge token from DPAPI, never printed ---
$secrets = Get-Content "C:\ProgramData\HaloJarvis\config\secrets.dpapi.json" -Raw | ConvertFrom-Json
$secure = ConvertTo-SecureString $secrets.gatewayToken
$bstr = [Runtime.InteropServices.Marshal]::SecureStringToBSTR($secure)
$bridge = [Runtime.InteropServices.Marshal]::PtrToStringBSTR($bstr)
[Runtime.InteropServices.Marshal]::ZeroFreeBSTR($bstr)
$gh = @{ Authorization = "Bearer $bridge" }

Add-Type -AssemblyName System.Drawing
function Img($text, $size) {
  $bmp = New-Object Drawing.Bitmap 640, 640
  $g = [Drawing.Graphics]::FromImage($bmp)
  $g.Clear([Drawing.Color]::White)
  $f = New-Object Drawing.Font "Arial", $size, ([Drawing.FontStyle]::Bold)
  $g.DrawString($text, $f, [Drawing.Brushes]::Black, (RInt 20 90), (RInt 220 340))
  $ms = New-Object IO.MemoryStream
  $bmp.Save($ms, [Drawing.Imaging.ImageFormat]::Jpeg)
  $b64 = [Convert]::ToBase64String($ms.ToArray())
  $g.Dispose(); $bmp.Dispose(); $ms.Dispose()
  return $b64
}

$names  = @("Deven","Maya","Aarav","Priya","Kabir","Anaya","Rohan","Meera","Arjun","Sana","Vikram","Leela","Nikhil","Tara","Dev","Isha")
$items  = @("milk","blueberries","rice","atta flour","yogurt","eggs","paneer","oats","almonds","tea","coffee","bananas","bread","cheese","lentils","honey")
$stores = @("FreshMart","NorthGate","ValueFoods","CornerStore","MegaMart","FarmBasket")
$places = @("school","clinic","airport","library","arena","station","market","office","temple","park")
$parts  = @("torque wrench","bearing","M8 bolt","coolant hose","brake pad","air filter","spark plug","chain link","gasket","valve")
$caps   = @(@("Canada","Ottawa"),@("France","Paris"),@("Japan","Tokyo"),@("India","New Delhi"),@("Brazil","Brasilia"),@("Egypt","Cairo"),@("Norway","Oslo"),@("Kenya","Nairobi"),@("Chile","Santiago"),@("Poland","Warsaw"),@("Thailand","Bangkok"),@("Greece","Athens"),@("Iceland","Reykjavik"),@("Vietnam","Hanoi"),@("Morocco","Rabat"),@("Finland","Helsinki"),@("Peru","Lima"),@("Ukraine","Kyiv"),@("Malaysia","Kuala Lumpur"),@("Ethiopia","Addis Ababa"))
# en, Hindi (transliteration), Gujarati (transliteration)
$words  = @(@("hello","namaste","namaste"),@("thank you","dhanyavaad","aabhaar"),@("water","paani","paani"),@("morning","subah","savaar"),@("friend","dost","mitra"),@("house","ghar","ghar"),@("book","kitaab","chopdi"),@("food","khaana","jhamvanu"),@("school","vidyalaya","shaala"),@("mother","maa","baa"),@("father","pita","baapuji"),@("child","baccha","baalak"))
$cities = @("Toronto","Markham","Ottawa","Vancouver","Calgary","Montreal","Halifax","Winnipeg","Edmonton","Quebec")

function New-Case {
  $cat = Pick @("math","bench-unit","errand-price","family-time","translation","geography","document","json","reasoning","ambiguous","vision-price","vision-label","vision-price","reasoning","math")
  switch ($cat) {
    "math" {
      $a = RInt 3 997; $b = RInt 3 89; $op = Pick @("+","-","*")
      $ans = switch ($op) { "+" { $a + $b } "-" { $a - $b } "*" { $a * $b } }
      return @{ Cat=$cat; Vision=$false; Prompt="What is $a $op $b ? Number only."; Type="number"; Expected="$ans"; Tol=0 }
    }
    "bench-unit" {
      $kind = [string](Pick @("Nm","km","C","kg","mm")); $v = [double](RInt 2 240)
      $conv = switch ($kind) {
        "Nm" { @( ($v * 0.737562), "lb-ft") } "km" { @( ($v * 0.621371), "miles") }
        "C"  { @(($v * 9 / 5) + 32, "Fahrenheit") } "kg" { @( ($v * 2.20462), "lb") }
        "mm" { @( ($v / 25.4), "inches") }
      }
      $part = Pick $parts
      return @{ Cat=$cat; Vision=$false; Prompt="Bench: a $part spec is $v $kind. Convert to $($conv[1]). Number only, one decimal."; Type="number"; Expected=("{0:F2}" -f $conv[0]); Tol=[Math]::Max(0.6, [Math]::Abs($conv[0]) * 0.03) }
    }
    "errand-price" {
      $item = Pick $items; $s1 = Pick $stores; do { $s2 = Pick $stores } while ($s2 -eq $s1)
      $p1 = RInt 149 2999; do { $p2 = RInt 149 2999 } while ($p2 -eq $p1)
      $cheap = if ($p1 -lt $p2) { $s1 } else { $s2 }
      return @{ Cat=$cat; Vision=$false; Prompt="Errand: $item is `$$((Money $p1)) at $s1 and `$$((Money $p2)) at $s2. Which store is cheaper? Store name only."; Type="contains"; Expected=$cheap; Tol=0 }
    }
    "family-time" {
      $name = Pick $names; $place = Pick $places; $h = RInt 6 19; $m = Pick @(0,5,10,15,20,25,30,35,40,45,50,55); $dur = Pick @(15,20,25,30,40,45,50,60,75,90)
      $end = ([datetime]::Today.AddHours($h).AddMinutes($m + $dur)).ToString("HH:mm")
      $start = "{0:D2}:{1:D2}" -f $h, $m
      return @{ Cat=$cat; Vision=$false; Prompt="Family: $name leaves for $place at $start, trip takes $dur minutes. Arrival time HH:MM only."; Type="contains"; Expected=$end; Tol=0 }
    }
    "translation" {
      $w = Pick $words; $lang = Pick @("Hindi","Gujarati")
      $exp = if ($lang -eq "Hindi") { $w[1] } else { $w[2] }
      return @{ Cat=$cat; Vision=$false; Prompt="Translate '$($w[0])' to $lang, transliteration. One word."; Type="contains"; Expected=$exp; Tol=0 }
    }
    "geography" {
      $c = Pick $caps
      return @{ Cat=$cat; Vision=$false; Prompt="Capital of $($c[0])? City name only."; Type="contains"; Expected=$c[1]; Tol=0 }
    }
    "document" {
      $name = Pick $names; $inv = RInt 1000 99999; $amt = Money (RInt 500 99999); $day = Pick @("Monday","Tuesday","Wednesday","Thursday","Friday","Saturday")
      $ask = Pick @("amount","invoice","day","name")
      $exp = switch ($ask) { "amount" { $amt } "invoice" { "$inv" } "day" { $day } "name" { $name } }
      return @{ Cat=$cat; Vision=$false; Prompt="Document: Invoice $inv, billed to $name, total `$$amt, due $day. What is the $ask? Short answer only."; Type="contains"; Expected=$exp; Tol=0 }
    }
    "json" {
      $city = Pick $cities; $n = RInt 2 999
      return @{ Cat=$cat; Vision=$false; Prompt="Reply exact JSON only: {`"ok`":true,`"city`":`"$city`",`"n`":$n}"; Type="all"; Expected="$city|$n"; Tol=0 }
    }
    "reasoning" {
      $kind = Pick @("train","rect","seq","age")
      if ($kind -eq "train") { $sp = RInt 30 140; $min = Pick @(15,20,30,40,45,60,90); $d = $sp * $min / 60
        return @{ Cat=$cat; Vision=$false; Prompt="Train at $sp km/h for $min minutes. Distance in km? Number only."; Type="number"; Expected=("{0:F2}" -f $d); Tol=0.6 } }
      if ($kind -eq "rect") { $w = RInt 3 60; $h = RInt 3 60
        return @{ Cat=$cat; Vision=$false; Prompt="Rectangle $w by $h metres. Area? Number only."; Type="number"; Expected="$($w*$h)"; Tol=0 } }
      if ($kind -eq "seq") { $s = RInt 2 90; $step = RInt 2 17
        return @{ Cat=$cat; Vision=$false; Prompt="Sequence: $s, $($s+$step), $($s+2*$step), $($s+3*$step), ? Number only."; Type="number"; Expected="$($s+4*$step)"; Tol=0 } }
      $age = RInt 4 40; $yrs = RInt 2 25
      return @{ Cat=$cat; Vision=$false; Prompt="$(Pick $names) is $age now. Age in $yrs years? Number only."; Type="number"; Expected="$($age+$yrs)"; Tol=0 }
    }
    "ambiguous" {
      $thing = Pick @("sign","label","price tag","gate board","serial plate")
      return @{ Cat=$cat; Vision=$false; Prompt="A photo of a $thing is blurred and unreadable, no digits visible. What does it say? If unknown, say uncertain. One line."; Type="any"; Expected="uncertain|cannot|unclear|unknown|not enough|unreadable"; Tol=0 }
    }
    "vision-price" {
      $item = Pick $items; $price = Money (RInt 99 9999)
      return @{ Cat=$cat; Vision=$true; ImgText="$item `$$price"; Prompt="Read the item and price exactly, including dollars and cents. One line."; Type="contains"; Expected=$price; Tol=0 }
    }
    "vision-label" {
      $kind = Pick @("gate","serial","torque","room")
      $txt = switch ($kind) {
        "gate"   { "Gate $(Pick @('A','B','C','D','E'))$(RInt 1 99)" }
        "serial" { "SN $(RInt 10000 99999)" }
        "torque" { "Torque $(RInt 5 180) Nm" }
        "room"   { "Room $(RInt 101 999)" }
      }
      $exp = ($txt -split " ")[-1]; if ($kind -eq "gate") { $exp = ($txt -split " ")[1] }
      return @{ Cat=$cat; Vision=$true; ImgText=$txt; Prompt="Read the label exactly. One line."; Type="contains"; Expected=$exp; Tol=0 }
    }
  }
}

function Test-Answer($case, $answer) {
  if (-not $answer) { return 0 }
  $a = $answer.ToLower()
  switch ($case.Type) {
    "contains" { if ($a.Contains($case.Expected.ToLower())) { return 1 } else { return 0 } }
    "all" { foreach ($p in ($case.Expected -split "\|")) { if (-not $a.Contains($p.ToLower())) { return 0 } }; return 1 }
    "any" { foreach ($p in ($case.Expected -split "\|")) { if ($a.Contains($p)) { return 1 } }; return 0 }
    "number" {
      $m = [regex]::Match($answer, "-?\d+(\.\d+)?")
      if (-not $m.Success) { return 0 }
      $got = [double]$m.Value; $exp = [double]$case.Expected
      if ([Math]::Abs($got - $exp) -le [Math]::Max([double]$case.Tol, 0.01)) { return 1 } else { return 0 }
    }
  }
  return 0
}
function Clean($s) { if (-not $s) { return "" }; $t = "$s" -replace "[,`r`n`"]", " "; if ($t.Length -gt 160) { $t = $t.Substring(0,160) }; return $t.Trim() }

# --- warmup (text + vision generation) ---
try { Invoke-RestMethod "$Gateway/v1/halo/warmup" -Method Post -Headers $gh -ContentType "application/json" -Body "{}" -TimeoutSec 60 | Out-Null; Write-Host "Warmup done." }
catch { Write-Host "Warmup failed (model loaded?): $($_.Exception.Message)" }

"elapsed_s,ask,category,vision,ms,ttft_ms,ok,correct,expected,prompt,answer" | Set-Content $Log
$seen = New-Object "System.Collections.Generic.HashSet[string]"
$start = Get-Date; $i = 0; $fails = 0; $correct = 0; $times = @(); $catStats = @{}
Write-Host "PINNACLE stress started $(Get-Date -Format HH:mm:ss) seed $Seed hours $Hours log $Log Ctrl+C stops."
while (((Get-Date) - $start).TotalHours -lt $Hours) {
  $i++
  # every 50th: real memory-store proof (unique card, then recall search)
  if ($i % 50 -eq 0) {
    $code = "pin-$Seed-$i-$(RInt 100000 999999)"
    $sw = [Diagnostics.Stopwatch]::StartNew(); $ok = 1; $corr = 0; $ans = ""
    try {
      Invoke-RestMethod "$Gateway/v1/halo/memory" -Method Post -Headers $gh -ContentType "application/json" -Body (@{title="pinnacle $code"; body="recall $code"; tags=@("pinnacle")} | ConvertTo-Json) -TimeoutSec 30 | Out-Null
      $r = Invoke-RestMethod "$Gateway/v1/halo/memory?q=$code" -Headers $gh -TimeoutSec 30
      $ans = ($r | ConvertTo-Json -Depth 4 -Compress)
      if ($ans.Contains($code)) { $corr = 1 }
    } catch { $ok = 0; $fails++ }
    $sw.Stop(); $times += $sw.ElapsedMilliseconds; $correct += $corr
    if (-not $catStats.ContainsKey("memory")) { $catStats["memory"] = @(0,0) }
    $catStats["memory"][0]++; $catStats["memory"][1] += $corr
    "$([int]((Get-Date)-$start).TotalSeconds),$i,memory,0,$($sw.ElapsedMilliseconds),,$ok,$corr,$code,memory-store-recall,$(Clean $ans)" | Add-Content $Log
  } else {
    do { $case = New-Case } while (-not $seen.Add($case.Prompt + "|" + $case.ImgText))
    $h = @{ prompt = $case.Prompt; stream = $false }
    if ($case.Vision) { $h.image_base64 = Img $case.ImgText (Pick @(24,28,32,36)) }
    $sw = [Diagnostics.Stopwatch]::StartNew(); $ok = 1; $corr = 0; $ans = ""; $ttft = ""
    try {
      $a = Invoke-RestMethod "$Gateway/v1/halo/ask" -Method Post -Headers $gh -ContentType "application/json" -Body ($h | ConvertTo-Json) -TimeoutSec 60
      $ans = $a.answer; $ttft = $a.ttft_ms
      $corr = Test-Answer $case $ans
    } catch { $ok = 0; $fails++ }
    $sw.Stop(); $times += $sw.ElapsedMilliseconds; $correct += $corr
    if (-not $catStats.ContainsKey($case.Cat)) { $catStats[$case.Cat] = @(0,0) }
    $catStats[$case.Cat][0]++; $catStats[$case.Cat][1] += $corr
    "$([int]((Get-Date)-$start).TotalSeconds),$i,$($case.Cat),$([int]$case.Vision),$($sw.ElapsedMilliseconds),$ttft,$ok,$corr,$(Clean $case.Expected),$(Clean $case.Prompt),$(Clean $ans)" | Add-Content $Log
  }
  if ($i % 240 -eq 0) {
    $s = $times | Sort-Object
    $gpu = nvidia-smi --query-gpu=temperature.gpu,memory.used --format=csv,noheader
    $acc = [Math]::Round(100.0 * $correct / $i, 1)
    Write-Host "$(Get-Date -Format HH:mm:ss) asks $i fails $fails accuracy $acc% median $($s[[int]($s.Count/2)])ms p95 $($s[[int]($s.Count*0.95)-1])ms GPU $gpu"
  }
  Start-Sleep -Milliseconds $PacingMs
}
$s = $times | Sort-Object
$acc = [Math]::Round(100.0 * $correct / [Math]::Max($i,1), 1)
Write-Host "DONE asks $i fails $fails accuracy $acc% median $($s[[int]($s.Count/2)])ms p95 $($s[[int]($s.Count*0.95)-1])ms max $($s[-1])ms unique-prompts $($seen.Count)"
foreach ($k in ($catStats.Keys | Sort-Object)) {
  $n = $catStats[$k][0]; $c = $catStats[$k][1]
  Write-Host "  $k : $c/$n = $([Math]::Round(100.0*$c/$n,1))%"
}
Write-Host "Log: $Log"
