(()=>{'use strict';
const labs={"94":{"title":"Signature Foundry","accent":"#22d3ee","theme":"signature-foundry","goal":"Skalibrować syntetyczny skaner nośników, rozpoznawać sygnatury z uwzględnieniem fałszywych alarmów, wydobywać materiał do analizy i zachować integralność dowodów.","phases":["Kalibracja detektora","Ślepa próba skanowania","Ekstrakcja materiału","Integralność i kwarantanna"],"maps":[{"n":["T1381","K1091"],"e":[252]},{"n":["T1381","S0477"],"e":[1]},{"n":["S0604","K1091"],"e":[1]},{"n":["S0589","T1325"],"e":[6]}]},"95":{"title":"Behavior Observatory","accent":"#c084fc","theme":"behavior-observatory","goal":"Przeprowadzić kontrolowany eksperyment na modelu aplikacji, zrekonstruować obserwowane skutki jej zachowania i przygotować raport ograniczony do potwierdzonych faktów.","phases":["Kalibracja obserwatorium","Odtwarzanie zachowania","Eksperyment kontrolny","Raport obserwacji"],"maps":[{"n":["S0857","K0857"],"e":[255]},{"n":["S0857","T1104"],"e":[252]},{"n":["S0857","K0817"],"e":[3]},{"n":["T1104","T1325"],"e":[247]}]},"96":{"title":"Packet Tribunal","accent":"#fbbf24","theme":"packet-tribunal","goal":"Zrekonstruować przepływy w syntetycznej sieci, odróżniać próbę naruszenia od potwierdzonego zdarzenia i zaplanować dalsze czynności na podstawie wiarygodnych dowodów.","phases":["Rekonstrukcja sesji","Wykrywanie anomalii","Konfrontacja źródeł","Plan dalszego badania"],"maps":[{"n":["S0875","K0817"],"e":[3]},{"n":["T1386","S0477"],"e":[3]},{"n":["T1137","S0856"],"e":[1]},{"n":["K1270","T1325"],"e":[247]}]}};

const el=(tag,text,cls)=>{const n=document.createElement(tag);if(text!=null)n.textContent=text;if(cls)n.className=cls;return n};
const btn=(text,action)=>{const b=el('button',text);b.type='button';b.addEventListener('click',action);return b};
const svg=(tag,attrs={},text)=>{const n=document.createElementNS('http://www.w3.org/2000/svg',tag);for(const [k,v] of Object.entries(attrs))n.setAttribute(k,String(v));if(text!=null)n.textContent=text;return n};
const canvas=(w,h)=>svg('svg',{viewBox:'0 0 '+w+' '+h,role:'img','aria-label':'Wizualizacja danych laboratoryjnych'});
const matches=(s,mode,tokens)=>mode==='ALL'?tokens.every(t=>s.includes(t)):tokens.some(t=>s.includes(t));
const sha=async s=>Array.from(new Uint8Array(await crypto.subtle.digest('SHA-256',new TextEncoder().encode(s))),v=>v.toString(16).padStart(2,'0')).join('');
function render(mission,stage,files,root,before=null){
 const l=labs[mission];if(!l||!files||stage>=4)return;
 const path='/evidence/observatory-'+(stage+1)+'.json';if(!files[path])return;
 const d=JSON.parse(files[path]),board=el('section',null,'observatory');board.dataset.kind=d.kind;board.style.setProperty('--obs-accent',l.accent);
 const head=el('div',null,'obs-head');head.append(el('small','GENESIS / OBSERVATORY · OP'+mission),el('h3',l.phases[stage]),el('p',l.goal));board.append(head);
 const steps=el('div',null,'obs-steps');for(let i=0;i<4;i++){const n=el('span',(i+1)+' · '+l.phases[i]);n.dataset.state=i===stage?'active':i<stage?'done':'locked';steps.append(n);}board.append(steps);
 const brief=el('details',null,'obs-brief');brief.open=true;brief.append(el('summary','Odprawa i kryteria oceny'),el('p',files['/evidence/'+(stage+1)+'-reference.txt']),el('p',files['/evidence/brief-'+(stage+1)+'.txt']));board.append(brief);
 if(d.case)board.append(el('code','CASE: '+d.case,'obs-case'));
 const live=el('p','', 'obs-status');live.setAttribute('role','status');
 const grid=el('div',null,'obs-grid');
 const card=(title,id,body=[])=>{const n=el('article',null,'obs-card');n.append(el('strong',title));if(id)n.append(el('code',id));n.append(...body);return n};
 function shell(cmd){const input=document.getElementById('cmd');if(input){input.value=cmd;input.focus({preventScroll:true});}}
 const selected=new Set();
 function choose(n,id,update){const b=btn('Oznacz',()=>{selected.has(id)?selected.delete(id):selected.add(id);const yes=selected.has(id);b.setAttribute('aria-pressed',String(yes));n.dataset.selected=String(yes);b.textContent=yes?'Usuń oznaczenie':'Oznacz';update();});b.setAttribute('aria-pressed','false');n.append(b);}
 function setLive(s){live.textContent=s}
 switch(d.kind){
 case 'calibrate':{
  const chart=canvas(360,190),results=el('div',null,'obs-grid');
  function paint(c){chart.replaceChildren();let tp=0,fp=0,tn=0,fn=0;for(let i=0;i<d.samples.length;i++){const s=d.samples[i],hit=matches(s.text,c.mode,c.tokens),truth=s.label==='ALERT';if(hit&&truth)tp++;else if(hit)fp++;else if(truth)fn++;else tn++;
   const x=8+i%3*118,y=8+Math.floor(i/3)*86;chart.append(svg('rect',{x,y,width:108,height:76,rx:7,fill:hit?'#173d49':'#202b40',stroke:hit!==truth?'#fb7185':'#22d3ee'}),svg('text',{x:x+54,y:y+23,'text-anchor':'middle',fill:'#e5edf8','font-size':11},'PRÓBKA '+(i+1)),svg('text',{x:x+54,y:y+45,'text-anchor':'middle',fill:'#a5f3fc','font-size':11},s.label),svg('text',{x:x+54,y:y+63,'text-anchor':'middle',fill:hit!==truth?'#fda4af':'#86efac','font-size':10},hit?'TRAFIENIE':'BRAK'));}
   results.replaceChildren(...[['TP',tp],['FP',fp],['TN',tn],['FN',fn]].map(([k,v])=>card(k,null,[el('b',String(v))])));setLive('Wynik próby reguły '+c.id+'; porównaj wszystkie warianty.');}
  for(const c of d.cards)grid.append(card('REGUŁA '+c.mode,c.id,[el('code',c.tokens.join(' · ')),btn('Testuj regułę',()=>paint(c))]));
  board.append(grid,chart,results,live);for(const s of d.samples)board.append(el('small',s.label+' · '+s.text));break;
 }
 case 'scanner':{
  board.append(el('p','Reguła '+d.mode+': '+d.tokens.join(' + ')));const progress=el('progress');progress.max=d.cards.length;progress.value=0;progress.setAttribute('aria-label','Przebadane próbki');const tested=new Set();
  for(const c of d.cards){const state=el('p','NIEBADANA','obs-chip');const n=card('PRÓBKA',c.id,[el('small',c.size+' bajtów'),state,btn('Skanuj próbkę',()=>{const hit=matches(files[c.path]||'',d.mode,d.tokens);state.textContent=hit?'TRAFIENIE · DO ANALIZY':'BRAK TRAFIENIA';state.dataset.hit=String(hit);tested.add(c.id);progress.value=tested.size;setLive('Przebadano '+tested.size+'/'+d.cards.length);}),btn('Wczytaj do konsoli',()=>shell('cat '+c.path))]);grid.append(n);}board.append(progress,grid,live);break;
 }
 case 'extract':{
  board.append(el('p','Znaczniki: '+d.startMarker+' … '+d.endMarker));const bytes=d.hex.match(/../g),memory=el('div',null,'obs-memory');let start=null,end=null;
  function paint(){memory.replaceChildren();for(const [i,b] of bytes.entries()){const cell=btn(i+' · '+b,()=>{if(start===null||end!==null){start=i;end=null;}else{end=i;const a=Math.min(start,end),z=Math.max(start,end);setLive('Wybrany zakres: '+a+'–'+z+' · '+(z-a+1)+' bajtów');}paint();});cell.dataset.selected=String(start!==null&&(end===null?i===start:i>=Math.min(start,end)&&i<=Math.max(start,end)));memory.append(cell);}}
  board.append(memory,btn('Wyczyść zakres',()=>{start=null;end=null;paint();setLive('Zaznacz początek i koniec fragmentu.');}),btn('Wczytaj nośnik',()=>shell('cat /evidence/carrier.hex')),live);paint();break;
 }
 case 'integrity':{
  board.append(el('p','Manifest SHA-256'),el('code',d.digest,'obs-case'));
  for(const c of d.cards){const out=el('code','Nie obliczono','obs-hash');grid.append(card('KOPIA',c.id,[out,btn('Oblicz SHA-256',async()=>{try{out.textContent=await sha(files[c.path]);}catch(e){out.textContent=e.message;}}),btn('Polecenie w konsoli',()=>shell('sha256sum '+c.path))]));}board.append(grid);break;
 }
 case 'sensors':{
  board.append(el('p','Wymagane klasy: '+d.required.join(' + ')+' · dostępne kanały: '+d.slots));const update=()=>setLive('Aktywne kanały: '+selected.size+'/'+d.slots+(selected.size>d.slots?' · przekroczono limit':''));
  for(const c of d.cards){const n=card(c.sensor,c.id,[el('small','Kanał '+c.channel)]);choose(n,c.id,update);grid.append(n);}board.append(grid,live);update();break;
 }
 case 'replay':{
  board.append(el('p',d.mode+' · '+d.question,'obs-notice'));let pos=0,filters=new Set(['PROCESS','FILE','NETWORK','DISPLAY']);const controls=el('div',null,'obs-actions'),timeline=canvas(360,126),tape=el('div',null,'obs-tape'),step=el('input');step.type='range';step.min=0;step.max=d.cards.length;step.value=0;step.setAttribute('aria-label','Pozycja odtwarzania');
  function paint(){timeline.replaceChildren(svg('path',{d:'M22 63H338',stroke:'#64748b','stroke-width':3}));tape.replaceChildren();for(const [i,c] of d.cards.entries()){const x=24+i*44,seen=i<pos;timeline.append(svg('circle',{cx:x,cy:63,r:9,fill:seen?'#c084fc':'#27364d',stroke:seen?'#f5d0fe':'#64748b'}),svg('text',{x,y:42,'text-anchor':'middle',fill:'#cbd5e1','font-size':10},String(c.time)));if(seen&&filters.has(c.channel)){const n=card(c.event,c.id,[el('small',c.channel+' · t='+c.time),el('code',c.result)]);tape.append(n);}}setLive('Pozycja '+pos+'/'+d.cards.length+' · widoczne kanały '+filters.size);}
  for(const channel of ['PROCESS','FILE','NETWORK','DISPLAY']){const b=btn(channel,()=>{filters.has(channel)?filters.delete(channel):filters.add(channel);b.setAttribute('aria-pressed',String(filters.has(channel)));paint();});b.setAttribute('aria-pressed','true');controls.append(b);}
  step.addEventListener('input',()=>{pos=Number(step.value);paint();});board.append(timeline,step,btn('Następne zdarzenie',()=>{pos=Math.min(pos+1,d.cards.length);step.value=pos;paint();}),btn('Cofnij do początku',()=>{pos=0;step.value=0;paint();}),controls,tape,live);paint();break;
 }
 case 'claims':case 'corroborate':case 'investigate':{
  const update=()=>setLive('Oznaczone pozycje: '+selected.size);
  if(d.trace)board.append(el('p','TRACE: '+d.trace));
  for(const c of d.cards){const text=d.kind==='claims'?c.basis+' · '+c.source:d.kind==='corroborate'?c.trace+' · podpis '+c.signed+' · '+c.result:'Zależność: '+c.requires;const n=card(c.claim||c.source||c.name,c.id,[el('p',text)]);choose(n,c.id,update);grid.append(n);}board.append(grid,live);update();break;
 }
 case 'network':{
  board.append(el('p','Sesja '+d.session+' · klient '+d.client));const topo=canvas(360,214),points={'CLIENT-A':[54,32],'CLIENT-B':[54,107],'CLIENT-C':[54,182],PROXY:[181,56],ARCHIVE:[307,143]};let current=null;
  function paint(){topo.replaceChildren();for(const [name,[x,y]] of Object.entries(points)){topo.append(svg('rect',{x:x-47,y:y-21,width:94,height:42,rx:7,fill:'#15293d',stroke:'#64748b'}),svg('text',{x,y:y+4,'text-anchor':'middle',fill:'#e2e8f0','font-size':10},name));}if(current){const a=points[current.from],b=points[current.to];if(a&&b){const dx=b[0]-a[0],dy=b[1]-a[1],len=Math.hypot(dx,dy),ux=dx/len,uy=dy/len,x1=a[0]+ux*48,y1=a[1]+uy*26,x2=b[0]-ux*48,y2=b[1]-uy*26;topo.append(svg('path',{d:'M'+x1+' '+y1+'L'+x2+' '+y2,stroke:'#fbbf24','stroke-width':3,'stroke-dasharray':'5 3',fill:'none'}),svg('polygon',{points:x2+','+y2+' '+(x2-ux*11+uy*5)+','+(y2-uy*11-ux*5)+' '+(x2-ux*11-uy*5)+','+(y2-uy*11+ux*5),fill:'#fbbf24'}));}}}
  for(const c of d.cards){const n=card('t='+c.time,c.id,[el('small',c.session),el('p',c.from+' → '+c.to+' · '+c.phase+' · '+c.bytes+' B'),btn('Pokaż przepływ',()=>{current=c;paint();setLive('Wyświetlono '+c.id+' · '+c.phase);})]);choose(n,c.id,()=>setLive('Oznaczone pakiety: '+selected.size));grid.append(n);}board.append(topo,grid,live);paint();break;
 }
 case 'traffic':{
  board.append(el('p','Próg z odprawy: '+d.threshold+' B'));const chart=canvas(360,180),slider=el('input');slider.type='range';slider.min=0;slider.max=Math.max(...d.cards.map(c=>c.bytes))+20;slider.value=0;slider.setAttribute('aria-label','Próbny próg');const max=Number(slider.max);
  function paint(){chart.replaceChildren();const t=Number(slider.value),y=145-125*t/max;chart.append(svg('path',{d:'M15 '+y+'H350',stroke:'#fbbf24','stroke-width':2,'stroke-dasharray':'4 3'}));for(const [i,c] of d.cards.entries()){const x=18+i*56,h=125*c.bytes/max;chart.append(svg('rect',{x,y:145-h,width:38,height:h,rx:4,fill:c.bytes>t?'#b45309':'#155e75'}),svg('text',{x:x+19,y:140-h,'text-anchor':'middle',fill:'#e2e8f0','font-size':10},String(c.bytes)),svg('text',{x:x+19,y:160,'text-anchor':'middle',fill:'#cbd5e1','font-size':10},String(c.window)));}setLive('Próbny próg: '+t+' B · liczba przekroczeń '+d.cards.filter(c=>c.bytes>t).length);}
  slider.addEventListener('input',paint);for(const c of d.cards){const n=card('Okno '+c.window,c.id,[el('p',c.bytes+' B')]);choose(n,c.id,()=>{});grid.append(n);}board.append(chart,slider,live,grid);paint();break;
 }
 default:throw Error('Nieobsługiwane stanowisko');
 }
 const actions=el('div',null,'obs-actions');actions.append(btn('Odczytaj dane w konsoli',()=>shell('cat '+path)),btn('Reset symulacji',()=>{const next=board.nextSibling;board.remove();render(mission,stage,files,root,next);}));board.append(actions);root.insertBefore(board,before);
}
window.GenesisObservatory=Object.freeze({labs,render,matches,questions:Object.fromEntries(Object.entries(labs).map(([m,l])=>[m,l.phases.map((p,i)=>p+'. Złóż raport zgodny z odprawą etapu '+(i+1)+'.')]))});
})();
