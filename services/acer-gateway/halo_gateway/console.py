# /console dashboard: MuseLink-inspired, zero external assets,
# token in memory only, no CDN/telemetry. Tailnet door only.
"""Halo console: frontend inspired by MuseLink's dashboard (MIT).

Dark sidebar workbench, overview cards, task/feed/token/policy panels.
Served by the gateway at /console; talks only to /v1/halo/* on this
origin with the bridge token the operator pastes in (kept in memory,
never stored). No external assets, no CDN, no telemetry.
"""

CONSOLE_HTML = """<!doctype html>
<html lang="en"><head><meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Halo Jarvis Console</title>
<style>
:root{--bg:#0b0f14;--panel:#121922;--panel2:#182231;--text:#e8eef6;--muted:#93a4b8;
--accent:#4da3ff;--ok:#3fb97c;--warn:#e0a23c;--danger:#e5534b;--border:#243144}
*{box-sizing:border-box}body{margin:0;background:var(--bg);color:var(--text);
font:15px/1.5 -apple-system,Segoe UI,Roboto,sans-serif;display:flex;min-height:100vh}
aside{width:220px;background:var(--panel);border-right:1px solid var(--border);padding:20px 14px}
aside h1{font-size:17px;margin:0 0 4px}aside p{color:var(--muted);font-size:12px;margin:0 0 18px}
nav button{display:block;width:100%;text-align:left;background:none;border:0;color:var(--text);
padding:10px 12px;border-radius:10px;cursor:pointer;font-size:14px}
nav button.active,nav button:hover{background:var(--panel2)}
main{flex:1;padding:24px;max-width:980px}
.card{background:var(--panel);border:1px solid var(--border);border-radius:14px;padding:18px;margin:0 0 16px}
.grid{display:grid;grid-template-columns:repeat(auto-fit,minmax(180px,1fr));gap:12px}
.big{font-size:26px;font-weight:700}.muted{color:var(--muted)}
.badge{display:inline-block;padding:2px 9px;border-radius:99px;font-size:12px;background:var(--panel2)}
.badge.ok{color:var(--ok)}.badge.warn{color:var(--warn)}.badge.danger{color:var(--danger)}
input,textarea,select{background:var(--panel2);border:1px solid var(--border);color:var(--text);
border-radius:10px;padding:10px 12px;width:100%;margin:6px 0}
button.act{background:var(--accent);color:#04101f;border:0;border-radius:99px;
padding:10px 20px;font-weight:700;cursor:pointer}
pre{white-space:pre-wrap;word-break:break-word;background:var(--panel2);
border-radius:10px;padding:12px;font-size:13px}
section{display:none}section.active{display:block}
@media(max-width:700px){body{flex-direction:column}aside{width:auto}}
</style></head><body>
<aside><h1>Halo Jarvis</h1><p>Epic-speed console · Acer gateway</p>
<nav>
<button data-tab="overview" class="active">Overview</button>
<button data-tab="ask">Ask</button>
<button data-tab="tasks">Tasks &amp; Feed</button>
<button data-tab="tokens">Tokens &amp; Policy</button>
<button data-tab="search">Indexed Search</button>
</nav>
<label class="muted">Bridge token (memory only)
<input id="token" type="password" autocomplete="off" placeholder="paste token"></label>
</aside>
<main>
<section id="overview" class="active"><div class="grid" id="cards"></div>
<div class="card"><h3>Status</h3><pre id="status">loading…</pre></div></section>
<section id="ask"><div class="card"><h3>Ask the small model</h3>
<textarea id="prompt" rows="3" placeholder="What am I looking at?"></textarea>
<input id="photo" type="file" accept="image/*">
<button class="act" id="askBtn">Ask (binary photo path)</button>
<pre id="answer"></pre></div></section>
<section id="tasks"><div class="card"><h3>Dispatch task (idempotent, DAG)</h3>
<input id="taskTitle" placeholder="Task title">
<button class="act" id="taskBtn">Submit task</button>
<h3>Live feed</h3><pre id="feed">—</pre></div></section>
<section id="tokens"><div class="card"><h3>Approval tiers &amp; sandbox</h3>
<pre id="policy">—</pre><h3>Scoped tokens</h3><pre id="tokenList">—</pre></div></section>
<section id="search"><div class="card"><h3>Indexed search</h3>
<input id="q" placeholder="search docs/repo">
<button class="act" id="searchBtn">Search</button><pre id="hits">—</pre></div></section>
</main>
<script>
const $=id=>document.getElementById(id);
const hdr=()=>({Authorization:'Bearer '+$('token').value});
document.querySelectorAll('nav button').forEach(b=>b.onclick=()=>{
 document.querySelectorAll('nav button,section').forEach(e=>e.classList.remove('active'));
 b.classList.add('active');$(b.dataset.tab).classList.add('active');refresh();});
async function j(path,opts={}){const r=await fetch(path,{...opts,headers:{...hdr(),...(opts.headers||{})}});
 return r.json();}
async function refresh(){
 const s=await j('/v1/halo/status').catch(e=>({error:String(e)}));
 $('status').textContent=JSON.stringify(s,null,2);
 const m=s.metrics||{};
 $('cards').innerHTML=[['Asks',m.asks??'—'],['Avg latency',(m.avg_latency_ms??'—')+' ms'],
  ['Avg TTFT',(m.avg_ttft_ms??'—')+' ms'],['Upstream',s.upstream?.reachable?'online':'offline']]
  .map(([k,v])=>`<div class="card"><div class="muted">${k}</div><div class="big">${v}</div></div>`).join('');
 $('policy').textContent=JSON.stringify(await j('/v1/halo/policy').catch(e=>({})),null,2);
 $('tokenList').textContent=JSON.stringify(await j('/v1/halo/tokens').catch(e=>({})),null,2);
 const f=await j('/v1/halo/feed?since=0').catch(e=>({events:[]}));
 $('feed').textContent=(f.events||[]).map(e=>`#${e.seq} ${e.kind} ${e.task_id} ${e.state}`).join('\\n')||'no events yet';
}
$('askBtn').onclick=async()=>{
 let photo_id=null;const f=$('photo').files[0];
 if(f){const up=await j('/v1/halo/photo',{method:'POST',body:await f.arrayBuffer(),
   headers:{'Content-Type':f.type}});photo_id=up.photo_id;}
 const body={prompt:$('prompt').value||'Describe this.',mode:photo_id?'vision':'text',photo_id};
 $('answer').textContent=JSON.stringify(await j('/v1/halo/ask',{method:'POST',
   headers:{'Content-Type':'application/json'},body:JSON.stringify(body)}),null,2);refresh();};
$('taskBtn').onclick=async()=>{
 await j('/v1/halo/tasks',{method:'POST',headers:{'Content-Type':'application/json',
  'Idempotency-Key':crypto.randomUUID()},body:JSON.stringify({title:$('taskTitle').value})});
 refresh();};
$('searchBtn').onclick=async()=>{
 $('hits').textContent=JSON.stringify(
  await j('/v1/halo/index/search?q='+encodeURIComponent($('q').value)),null,2);};
refresh();setInterval(refresh,15000);
</script></body></html>
"""
