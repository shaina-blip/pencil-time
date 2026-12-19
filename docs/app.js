'use strict';
const KEY='pencil-time-v1';
const starter=['Murdoku','Sudoku','Crossword','Logic grid','Word search'];
const words=['Breezy','Easy','Some thinking','Tricky','Brutal'];
const $=id=>document.getElementById(id);
const node=(tag,txt,cls)=>{const n=document.createElement(tag); if(txt!=null)n.textContent=txt;if(cls)n.className=cls;return n};
function load(){try{return JSON.parse(localStorage.getItem(KEY))||{}}catch{return {}}}
let state=Object.assign({types:starter,entries:[],active:null,last:'Murdoku'},load());
let rating=state.active?.rating||0, view='timer', resetOpen=false;
function persist(){try{localStorage.setItem(KEY,JSON.stringify(state));return true}catch{$('notice').textContent='This browser couldn’t save to storage. Export your entries before closing.';return false}}
const age=(a,now=Date.now())=>a?Math.max(0,a.ms+(a.since==null?0:Math.max(0,now-a.since))):0;
const pad=n=>String(n).padStart(2,'0');
function fmt(ms){const s=Math.max(0,Math.floor(ms/1000)),h=Math.floor(s/3600),m=Math.floor(s/60)%60;return (h?h+':':'')+pad(m)+':'+pad(s%60)}
function median(a){const b=[...a].sort((x,y)=>x-y), i=Math.floor(b.length/2);return b.length?(b.length%2?b[i]:(b[i-1]+b[i])/2):null}
function resetFilters(){for(const id of ['type','jfilter','pfilter']){const n=$(id), last=n.value;n.replaceChildren();if(id!=='type')n.add(new Option('All puzzle types',''));for(const t of state.types)n.add(new Option(t,t));n.value=id==='type'?(state.active?.type||state.last):(state.types.includes(last)?last:'');}}
function tick(){$('elapsed').textContent=fmt(age(state.active))}
function incrementRef(ref){
const m=ref.match(/^(.*(?:#\s*|\bpuzzle\s+|\bno\.\s*))(\d{1,14})$/i)||ref.match(/^()(\d{1,14})$/);
return m?m[1]+String(Number(m[2])+1).padStart(m[2].length,'0'):null;
}
function nextRef(){const last=state.entries.find(e=>e.type===$('type').value);return last?.ref?incrementRef(last.ref):null}
function begin(ref=''){resetOpen=false;state.active={type:$('type').value,ms:0,since:Date.now(),ref};rating=0;$('ref').value=ref;$('note').value='';$('notice').textContent=''}
function renderTimer(){let a=state.active, review=a?.review, running=a?.since!=null;
$('type').disabled=!!a;$('custom').hidden=!!a;if(a)$('add').hidden=true;$('controls').hidden=!!review;$('save').hidden=!review;
$('start').textContent=running?'Pause':a?'Resume':'Start';$('finish').hidden=!a;$('discard').hidden=!a||resetOpen;$('discard').setAttribute('aria-expanded',String(resetOpen&&!!a));$('resetBox').hidden=!a||!resetOpen;
const next=a?null:nextRef();$('nextBox').hidden=!next;$('nextLabel').textContent=next||'';$('activeLabel').hidden=!a?.ref||!!review;$('activeLabel').textContent=a?.ref||'';
$('phase').textContent=review?'SOLVE COMPLETE':running?'TIMING YOUR SOLVE':a?'PAUSED':'READY TO SOLVE';tick();
for(const b of $('ratings').children)b.setAttribute('aria-pressed',String(Number(b.dataset.rating)===rating));
$('ratingHint').textContent=rating?words[rating-1]:'Optional. Rate the puzzle, not yourself.';
}
function show(v){view=v;for(const b of document.querySelectorAll('[data-view]'))b.setAttribute('aria-pressed',String(b.dataset.view===v));for(const id of ['timer','journal','patterns'])$(id).hidden=id!==v;if(v==='journal')journal();if(v==='patterns')patterns()}
function journal(){const f=$('jfilter').value,list=state.entries.filter(e=>!f||e.type===f);$('entries').replaceChildren();$('empty').textContent=list.length?'':'No solves here yet. Save a timed puzzle to start your journal.';$('export').hidden=!state.entries.length;
for(const e of list){const li=node('li'),row=node('div',null,'entryhead');row.append(node('strong',e.type+(e.ref?' · '+e.ref:'')),node('strong',fmt(e.ms)));li.append(row,node('div',new Date(e.date).toLocaleDateString(undefined,{month:'short',day:'numeric',year:'numeric'})+(e.rating?' · '+e.rating+'/5 '+words[e.rating-1]:' · Not rated'),'muted'));if(e.note)li.append(node('div',e.note));$('entries').append(li)}}
function patterns(){
const f=$('pfilter').value, list=state.entries.filter(e=>!f||e.type===f), stats=$('stats');stats.replaceChildren();
if(!list.length){stats.append(node('p','Save a solve to see your first stats here.','muted'));return}
const ms=list.map(e=>e.ms), metrics=node('div',null,'metricset');
for(const [k,v] of [['Solves',list.length],['Median',fmt(median(ms))],['Fastest',fmt(ms.reduce((a,b)=>Math.min(a,b),Infinity))]]){const m=node('div',null,'metric');m.append(node('b',v),node('span',k));metrics.append(m)}stats.append(metrics);
stats.append(node('h3','Recent solve times'));
const series=[...list].reverse().slice(-20);
if(series.length<2) stats.append(node('p','Log one more solve to see a trend.','muted'));else{
const max=series.reduce((a,b)=>Math.max(a,b.ms),1000), pts=series.map((e,i)=>[16+i*288/(series.length-1),105-e.ms/max*85]);
const svg=document.createElementNS('http://www.w3.org/2000/svg','svg');svg.setAttribute('viewBox','0 0 320 122');svg.setAttribute('class','trend');svg.setAttribute('role','img');svg.setAttribute('aria-label','Most recent '+series.length+' solve times, oldest to newest. First '+fmt(series[0].ms)+', last '+fmt(series.at(-1).ms)+'.');
const line=document.createElementNS(svg.namespaceURI,'polyline');line.setAttribute('points',pts.map(p=>p.join(',')).join(' '));line.setAttribute('stroke','#59288b');line.setAttribute('stroke-width','3');line.setAttribute('fill','none');svg.append(line);
for(const [i,[x,y]] of pts.entries()){const dot=document.createElementNS(svg.namespaceURI,'circle');dot.setAttribute('cx',x);dot.setAttribute('cy',y);dot.setAttribute('r','4');dot.setAttribute('fill','#59288b');const title=document.createElementNS(svg.namespaceURI,'title');title.textContent=series[i].type+' · '+fmt(series[i].ms);dot.append(title);svg.append(dot)}stats.append(svg,node('p','Oldest to newest · last '+series.length+' solves','muted'))}
stats.append(node('h3','By felt difficulty'));
const by=words.map((w,i)=>[w,list.filter(e=>e.rating===i+1)]);
if(!by.some(([,a])=>a.length)){stats.append(node('p','Add a difficulty rating to compare how long easy and tricky puzzles take.','muted'));return}
const table=node('table',null,'breakdown'), head=node('thead'),headrow=node('tr'),body=node('tbody');for(const f of ['Difficulty','Solves','Median']){const th=node('th',f);th.scope='col';headrow.append(th)}head.append(headrow);
for(const [w,subset] of by){if(!subset.length)continue; const row=node('tr');row.append(node('td',w),node('td',subset.length),node('td',fmt(median(subset.map(e=>e.ms)))));body.append(row)}table.append(head,body);stats.append(table,node('p',f?'Compare times within the same difficulty.':'Pick a puzzle type to compare like with like.','muted')); }
for(const b of document.querySelectorAll('[data-view]'))b.onclick=()=>show(b.dataset.view);
$('jfilter').onchange=journal;$('pfilter').onchange=patterns;
$('type').onchange=()=>{state.last=$('type').value;persist();renderTimer()};
$('custom').onclick=()=>{$('add').hidden=!$('add').hidden;if(!$('add').hidden)$('newtype').focus()};
$('add').onsubmit=e=>{e.preventDefault();const v=$('newtype').value.trim();if(!v)return;const existing=state.types.find(t=>t.toLowerCase()===v.toLowerCase());if(!existing)state.types=[...state.types,v];state.last=existing||v;persist();resetFilters();renderTimer();$('newtype').value='';$('add').hidden=true;$('type').focus()};
$('start').onclick=()=>{const a=state.active;if(!a){begin()}else if(a.since!=null){a.ms=age(a);a.since=null}else a.since=Date.now();persist();renderTimer()};
$('next').onclick=()=>{const ref=nextRef();if(state.active||!ref)return;begin(ref);persist();renderTimer();$('start').focus()};
$('finish').onclick=()=>{const a=state.active;if(!a)return;a.ms=age(a);a.since=null;a.review=true;a.finished=Date.now();persist();renderTimer();$('ratings').firstElementChild.focus()};
$('discard').onclick=()=>{if(!state.active)return;resetOpen=true;renderTimer();$('keepTimer').focus()};
$('keepTimer').onclick=()=>{resetOpen=false;renderTimer();$('discard').focus()};
$('resetTimer').onclick=()=>{if(!resetOpen||!state.active)return;state.active=null;resetOpen=false;rating=0;$('ref').value=$('note').value='';if(persist())$('notice').textContent='Timer reset. Saved solves are unchanged.';renderTimer();$('start').focus()};
$('back').onclick=()=>{state.active.review=false;persist();renderTimer();$('start').focus()};
for(let i=0;i<5;i++){const b=node('button',i+1,'outline');b.type='button';b.dataset.rating=i+1;b.setAttribute('aria-label',(i+1)+' out of 5: '+words[i]);b.onclick=()=>{rating=rating===i+1?0:i+1;state.active.rating=rating;persist();renderTimer()};$('ratings').append(b)}
for(const id of ['ref','note']){$(id).value=state.active?.[id]||'';$(id).oninput=()=>{if(state.active){state.active[id]=$(id).value;persist()}}}
$('save').onsubmit=e=>{e.preventDefault();const a=state.active;if(!a?.review)return;state.entries.unshift({type:a.type,ms:a.ms,date:a.finished||Date.now(),rating,ref:$('ref').value.trim(),note:$('note').value.trim()});state.active=null;resetOpen=false;rating=0;$('ref').value=$('note').value='';if(persist())$('notice').textContent='Saved '+a.type+' · '+fmt(a.ms)+'.';renderTimer();$('start').focus()};
$('export').onclick=()=>{const quote=v=>{let s=String(v??'');if(/^[\s]*[=+\-@]/.test(s))s="'"+s;return '"'+s.replaceAll('"','""')+'"'};const rows=[['Puzzle type','Date','Seconds','Difficulty (1–5)','Book / puzzle #','Note'],...state.entries.map(e=>[e.type,new Date(e.date).toISOString(),Math.round(e.ms/1000),e.rating||'',e.ref,e.note])];const url=URL.createObjectURL(new Blob([rows.map(r=>r.map(quote).join(',')).join('\r\n')],{type:'text/csv;charset=utf-8'}));const a=node('a');a.href=url;a.download='pencil-time-solves.csv';document.body.append(a);a.click();a.remove();setTimeout(()=>URL.revokeObjectURL(url),2000)};
addEventListener('storage',e=>{if(e.key===KEY){resetOpen=false;state=Object.assign({types:starter,entries:[],active:null,last:'Murdoku'},load());rating=state.active?.rating||0;for(const id of ['ref','note'])$(id).value=state.active?.[id]||'';resetFilters();renderTimer();show(view)}});
resetFilters();renderTimer();setInterval(tick,250);document.addEventListener('visibilitychange',tick);

