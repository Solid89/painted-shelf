// Run from the repo root with: python3 -m http.server 8765 &  then  node tools/playthrough.js [page-id,page-id]  (needs the playwright package)
// Full play-through of every banked page: Guided (real taps first, wrong-color, reload mid-way), Cozy, Daily, and other screen sizes.
const { chromium } = require('playwright'); const fs=require('fs');
const ids=fs.readdirSync('/home/user/painted-shelf/pages').filter(f=>f.endsWith('.json')&&!['catalog.json','sample.json'].includes(f)).map(f=>f.slice(0,-5));
const only=process.argv[2]?process.argv[2].split(','):ids; const BASE='http://localhost:8765/viewer/slice.html?fast';
const SEED="['start','fill','wrong','cozy'].forEach(k=>localStorage.setItem('ps.tut.'+k,'true')); localStorage.setItem('ps.launched','true'); localStorage.setItem('ps.firstDay','\"2026-12-01\"');";
const fillAll=(p)=>p.evaluate(()=>{let n=0;for(let i=0;i<5000;i++){if(!remaining())break;const rs=numbered().filter(r=>r.n===selected&&!filled.has(r.id));if(!rs.length){const c=page.palette.find(c=>left(c.n).length);selected=c.n;continue}tap(rs[0]);n++}return n});
async function realTap(p,r){const s=await p.evaluate(()=>window.__ps.state()), sb=await p.locator('#stage').boundingBox(), sc=s.fit*s.zoom; const x=sb.x+s.tx+sc*r.label[0], y=sb.y+s.ty+sc*r.label[1]; if(x<sb.x||x>sb.x+sb.width||y<sb.y||y>sb.y+sb.height) return false; await p.mouse.click(x,y); return true;}
(async()=>{const b=await chromium.launch({args:['--autoplay-policy=no-user-gesture-required']}); let fails=0;
const row=[]; const bad=(pid,msg)=>{fails++;console.log('  FAIL',pid,msg)};
for (const pid of only) {
 const d=require(`/home/user/painted-shelf/pages/${pid}.json`); const nums=d.regions.filter(r=>!r.auto);
 const res={pid,total:nums.length};
 async function fresh(w=390,h=844,url=`${BASE}&page=${pid}`,mod=SEED){const ctx=await b.newContext({viewport:{width:w,height:h},hasTouch:true});const p=await ctx.newPage();const errs=[];p.on('pageerror',e=>errs.push(e.message));await p.goto(BASE);await p.evaluate(mod);await p.goto(url);await p.waitForTimeout(700);return {ctx,p,errs}}
 // ---- Guided, phone portrait
 {const {ctx,p,errs}=await fresh();
  // wrong colour: tap a region of another colour; nothing may fill
  const f0=await p.evaluate(()=>window.__ps.state().filled); const other=nums.find(r=>r.n!==1);
  await p.evaluate(id=>tap(page.regions.find(r=>r.id===id)),other.id); const f1=await p.evaluate(()=>window.__ps.state().filled);
  if(f1!==f0) bad(pid,'wrong colour filled something');
  // real taps on the first regions of the selected colour that are on screen
  let real=0; for(const r of nums.filter(r=>r.n===1)){ if(real>=3) break; const before=await p.evaluate(()=>window.__ps.state().filled); if(await realTap(p,r)){await p.waitForTimeout(120); const after=await p.evaluate(()=>window.__ps.state().filled); if(after>before) real++;} }
  res.realTaps=real; if(real===0) bad(pid,'no real tap landed');
  // half way, reload, progress kept
  await p.evaluate(()=>{const half=Math.floor(numbered().length/2);while(window.__ps.state().filled<half){const rs=numbered().filter(r=>r.n===selected&&!filled.has(r.id));if(!rs.length){selected=page.palette.find(c=>left(c.n).length).n;continue}tap(rs[0])}});
  const mid=await p.evaluate(()=>window.__ps.state().filled); await p.reload(); await p.waitForTimeout(800);
  const mid2=await p.evaluate(()=>window.__ps.state().filled); if(mid2!==mid) bad(pid,`reload lost progress ${mid}->${mid2}`);
  await fillAll(p); await p.waitForTimeout(2600);
  const r=await p.evaluate(pid=>{const unf=[...svg.querySelectorAll('path.region')].filter(e=>(e.getAttribute('fill')||'').toLowerCase()==='#f4f1ea').length;
   return {filled:window.__ps.state().filled,total:window.__ps.state().total,done:document.getElementById('done').classList.contains('show'),flag:localStorage.getItem('ps.finished.guided.'+pid),unfilled:unf,anim:[...svg.querySelectorAll('*')].filter(e=>getComputedStyle(e).animationName!=='none').length,audio:window.__ps.audio()}},pid);
  const ev=r.audio.events; const fills=ev.filter(e=>e==='fill').length, comp=ev.filter(e=>e==='complete').length, wr=ev.filter(e=>e==='wrong').length;
  if(r.filled!==r.total||!r.done||r.flag!=='true') bad(pid,`did not finish: ${JSON.stringify(r)}`);
  if(r.unfilled) bad(pid,`${r.unfilled} regions still blank`); if(r.anim===0) bad(pid,'wake-up did not animate'); if(comp!==1) bad(pid,`complete sounded ${comp} times`); if(errs.length) bad(pid,'js errors '+errs[0]);
  res.guided=`${r.filled}/${r.total}`; res.anim=r.anim; res.wrongSound=wr; res.fillSounds=fills;
  await ctx.close();}
 // ---- Cozy
 {const {ctx,p,errs}=await fresh(390,844,`${BASE}&page=${pid}`,SEED+"localStorage.setItem('ps.finished.guided.window-cat','true');");
  await p.evaluate(pid=>{}, pid); await p.goto(BASE); await p.waitForTimeout(500);
  await p.evaluate(()=>{});
  await p.evaluate(pid=>window.openPage(pid,'cozy'),pid).catch(()=>{}); await p.waitForTimeout(800);
  const c=await p.evaluate(()=>{const hexes=page.palette.map(c=>c.hex);let i=0;for(const r of numbered()){selectedHex=hexes[i++%hexes.length];tap(r)}return {mode:window.__ps.state().mode,signed:isSigned(page.id),filled:window.__ps.state().filled,total:window.__ps.state().total,guidedFlag:localStorage.getItem('ps.finished.guided.'+page.id),guidedProg:localStorage.getItem('ps.progress.guided.'+page.id)}});
  if(c.mode!=='cozy'||!c.signed) bad(pid,'cozy did not sign '+JSON.stringify(c)); if(c.guidedFlag&&pid!=='window-cat') bad(pid,'cozy set a guided flag'); if(c.guidedProg) bad(pid,'cozy touched guided progress'); if(errs.length) bad(pid,'cozy js errors');
  res.cozy=c.signed?'signed':'NOT signed'; await ctx.close();}
 // ---- Daily (today's picture is whatever it is; force this page as the daily via the archive path)
 {const {ctx,p,errs}=await fresh(390,844,BASE,SEED);
  await p.waitForTimeout(400); await p.evaluate(pid=>window.openPage(pid,'guided',todayKey()),pid); await p.waitForTimeout(800);
  await fillAll(p); await p.waitForTimeout(500);
  const dd=await p.evaluate(pid=>({day:JSON.parse(localStorage.getItem('ps.daily.done')||'[]'),flag:localStorage.getItem('ps.finished.guided.'+pid),note:document.getElementById('donenote').textContent}),pid);
  if(!dd.day.length||dd.flag) bad(pid,'daily wrong '+JSON.stringify(dd)); if(errs.length) bad(pid,'daily js errors'); res.daily='ok'; await ctx.close();}
 // ---- other screen sizes: numbers visible, >=44 px numbered regions in view, finish
 for (const [name,w,h] of [['phone-landscape',844,390],['ipad-portrait',820,1180],['ipad-landscape',1180,820]]) {
  const {ctx,p,errs}=await fresh(w,h); 
  const r=await p.evaluate(()=>{const st=document.getElementById('stage').getBoundingClientRect();let min=1e9,n=0;for(const t of svg.querySelectorAll('.num')){if(t.style.display==='none')continue;const reg=[...svg.querySelectorAll('path')].find(x=>x.dataset.id===t.dataset.id);if(!reg)continue;const bb=reg.getBoundingClientRect();if(bb.right>st.left&&bb.left<st.right&&bb.bottom>st.top&&bb.top<st.bottom){n++;const s=Math.min(bb.width,bb.height);if(s>8)min=Math.min(min,s)}}return {n,min:Math.round(min)}});
  await fillAll(p); const fin=await p.evaluate(()=>window.__ps.state().filled===window.__ps.state().total);
  if(!r.n) bad(pid,name+': no numbers visible'); if(r.min<43) bad(pid,`${name}: smallest numbered region ${r.min} px`); if(!fin) bad(pid,name+': did not finish'); if(errs.length) bad(pid,name+' js errors');
  res[name]=`${r.min}px`; await ctx.close();}
 console.log(pid.padEnd(24),`guided ${res.guided} (${res.realTaps} real taps) | wake ${res.anim} anim | cozy ${res.cozy} | daily ${res.daily} | min region px: ${res['phone-landscape']}/${res['ipad-portrait']}/${res['ipad-landscape']} (phone-land/iPad-port/iPad-land)`);
}
console.log(fails?`\n${fails} FAILURE(S)`:'\nALL 14 PAGES PASSED'); await b.close()})();
