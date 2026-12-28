# Discussion seeds (post these in GitHub Discussions)
1. Epic speed: is 2B enough? REA/OCR gate results and the 4B fallback.
2. Warmup design: vision-encoder cold start 503 — best keep-warm cadence?
3. Tailnet-only everything: Serve vs Funnel, PIN, scoped tokens.
4. Halo HUD paging: 2-line pages, click grammar, glance design.
5. Platform builds: Deck console, macOS gateway, unsigned iOS CI.
6. MuseLink extraction: what else is worth porting natively?
Enable Discussions in repo Settings > General > Features, then post
each seed as its own thread. (API token used by automation cannot
create discussions; owner enables once.)

## Pinnacle 24h FINAL — 101,593 asks, 0 fails, 66.8%

DONE 101,593/0/0 skipped, median 197ms, p95 745ms, max 6,612ms, 99,604 unique, GPU 55C/45W final (86.5C peak), 1,262.6Wh. Triple-verified per-category in STRESS-LOG.md. Weak: translation 0/24, bench-unit 12.3%, document 38.5%. Next: 1h voice+features, speed test, training month. Comment/discuss on GitHub Discussions.


## Hey Jarvis voice 1h FINAL — 770 asks, 0 fails, 68.8%

DONE 770/0, 0 false wakes, TTFT 394/500ms, clause 465/576ms, stop 46/49ms, proxy-total 736/905ms, GPU 43.9C/34.87W/3,373MiB, seed 1798235542. Triple-verified per-feature in STRESS-LOG.md (asks sum 770; 530/770=68.8%; checkpoint 720+50). Gates honest: fails/false-wakes/stop PASS; TTFT p95, proxy p95 (905>900 marginal), accuracy <90% FAIL. Weak: phone-mode/wake/translation 0%, firmware-ota 2.6%, ar-studio-sdk 10.5%. Next: feature stress, speed test, train all night / training month. Comment/discuss on GitHub Discussions.

## Trained-model pinnacle 15-min FINAL — 880 asks, 0 fails, 83.6%

DONE 880/0/0 skipped, median 260ms, p95 828ms, max 944ms, 865 unique, GPU 70.1C/3,819MiB, seed 1798308788. Triple-verified: denominators sum 880; 736/880=83.6%; checkpoints 720+160=880. Vs 24h baseline 66.8%/197/745ms: bench-unit 12.3->93.4%, translation 0/24->70.8%, family-time 45.8->71.6%. Honest: document regressed 38.5->25.4%; median gate <=250 FAIL by 10ms, p95 <=800 FAIL by 28ms; accuracy >=75 PASS. Loaded LoRA proof only, no swap claim. Comment/discuss on GitHub Discussions.

## Trained-model pinnacle 1-hour FINAL — 3,509 asks, 0 fails, 84.4%

DONE 3509/0/0 skipped, median 262ms, p95 910ms, max 4961ms, 3449 unique, GPU peak 86.6C, seed 1798309810. Triple-verified: denominators sum 3509; 2961/3509=84.4%; checkpoints 3360+149=3509. Vs 24h baseline 66.8%/197/745ms: +17.6 points; bench-unit 12.3->94.7%, math 70.4->98.4%, family-time 45.8->75.8%. Vs 15-min trained 83.6%: held over 4x asks. Honest: document still weak 30.7% (96/313) = tonight's training target; median/p95 gates FAIL, thermal throttling late (GPU 58-61C -> 86.6C, p95 815->910ms, median held). Loaded LoRA proof only, no swap claim. Comment/discuss on GitHub Discussions.

## Trained-model Hey Jarvis voice 1-hour FINAL — 967 asks, 0 fails, 75.5%

DONE 967/0, 0 false wakes, TTFT 402/487ms, clause 446/546ms, stop 47/49ms, proxy-total 716/873ms, GPU 39.9C/6.55W/3,301MiB, seed 1798386634. Triple-verified per-feature in STRESS-LOG.md (asks sum 967; 730/967=75.5%; checkpoint 960+7). Vs pre-training voice 770/0, 68.8%, proxy 736/905ms: +6.7 points, proxy improved, translation 0->75%, ar-studio-sdk 10.5->100%. Weak: phone-mode/firmware-ota/wake 0%, video-pebble 20.8%, map-compass 22.9%. Gates: fails/false-wakes/stop/proxy-p95 PASS; TTFT p95, accuracy <90% FAIL. Next: feature stress proof, speed test. Comment/discuss on GitHub Discussions.

## Feature stress 15-min FINAL — all 20 features, 939 asks, 0 fails, 74.7%

DONE 939/0, TTFT 191/468ms, complete 225/480ms, GPU 53C/36.76W/3,614MiB, seed 1798390295. Triple-verified per-feature in STRESS-LOG.md (asks sum 939 = 19x47+46; 701/939=74.7%; checkpoint 900+39). Perfect 100% on 12 features. Weak: phone-mode/firmware-ota/wake 0%, video-pebble 14.9%, map-compass 21.3%, camera-vision/translation 85.1%, battery-sensors 87.2% — several probe/sim/roadmap classes, not live hardware. Next: speed test re-score. Comment/discuss on GitHub Discussions.

## Night-2 checkpoint-150 pinnacle grade FINAL — 925 asks, 0 fails, 75.9% (regression)

DONE 925/0/0 skipped, median 232ms, p95 765ms, max 926ms, 909 unique, GPU ~54.5C/3,418MiB, seed 1798400232. Triple-verified: denominators sum 925; 702/925=75.9%; checkpoints 720+205=925. Honest regression vs night-1 83.6%/84.4%: bench-unit collapsed 94.7->32.9%, document 30.7->23.8%, translation 70.8->12.5%; family-time up 75.8->84.4%. Speed gates PASS (232<=250, 765<=800). Night-2 eval gate FAILS, no resident swap; night-1 remains champion. Comment/discuss on GitHub Discussions.

## Pinnacle 1-hour failure-mining FINAL — 3,706 asks, 0 fails, 76.7%

DONE 3706/0/0 skipped, median 227ms, p95 758ms, max 2808ms, 3642 unique, GPU ~50-55.4C/3,439-3,501MiB, seed 1798401488. Triple-verified: denominators sum 3,706; 2842/3706=76.7%; checkpoints 3600+106=3706. Loaded-model identity uncertain — numbers track night-2 checkpoint-150, not claimed as night-1. Targets: bench-unit 25.8% (79/306), document 22.7% (68/299), translation 8.3% (2/24), vision-label 77.5%. Speed gates PASS. Comment/discuss on GitHub Discussions.
