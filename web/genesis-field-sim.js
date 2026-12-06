(()=>{'use strict';
const labs={"91":{"title":"Scene Sentinel","accent":"#38bdf8","theme":"scene-sentinel","goal":"Zabezpieczyć miejsce incydentu w granicach mandatu, rozróżnić dane trwałe i ulotne oraz udokumentować stan dowodów i przekazanie.","phases":["Plan miejsca zdarzenia","Kolejność zabezpieczenia","Dane ulotne i trwałe","Ciągłość przejęcia"],"maps":[{"n":["T2055","T1542"],"e":[245]},{"n":["S0607","K1153"],"e":[6]},{"n":["K0804","K1153"],"e":[253]},{"n":["T1325","T1542"],"e":[247]}]},"92":{"title":"Escalation Chamber","accent":"#f472b6","theme":"escalation-chamber","goal":"Stosować fikcyjną procedurę eskalacji, ocenić ryzyko rezydualne i odróżnić potwierdzone fakty od przypuszczeń w raporcie po incydencie.","phases":["Drzewo kwalifikacji","Macierz ryzyka","Niezależna korekta","Raport po incydencie"],"maps":[{"n":["K0946","T1250"],"e":[67]},{"n":["T1933","K1208"],"e":[233]},{"n":["T1332","K0946"],"e":[5]},{"n":["S0731","T1332"],"e":[5]}]},"93":{"title":"Imaging Dock","accent":"#4ade80","theme":"imaging-dock","goal":"Przygotować syntetyczny nośnik i zestaw do obrazowania, rozpoznać typy nośników, przetestować blokadę zapisu i zweryfikować kopię zakresu danych.","phases":["Stanowisko obrazowania","Rozpoznanie nośników","Próba blokady zapisu","Odczyt zakresu"],"maps":[{"n":["T1282","T1490"],"e":[246]},{"n":["S0603","K1055"],"e":[1]},{"n":["T1282","S0589"],"e":[6]},{"n":["S0604","K1163"],"e":[1]}]}};

const el=(tag,text,cls)=>{const n=document.createElement(tag);if(text!=null)n.textContent=text;if(cls)n.className=cls;return n};
const btn=(text,action)=>{const b=el('button',text);b.type='button';b.addEventListener('click',action);return b};
const hexbytes=s=>s.match(/../g)||[];
function render(mission,stage,files,root,before=null){
 const l=labs[mission];if(!l||!files||stage>=4)return;
 const path='/evidence/field-'+(stage+1)+'.json';if(!files[path])return;
 const d=JSON.parse(files[path]),board=el('section',null,'field-sim');board.dataset.kind=d.kind;board.style.setProperty('--field-accent',l.accent);
 const head=el('header',null,'field-head');head.append(el('small','GENESIS / FIELD SIMULATION · OP'+mission),el('h3',l.phases[stage]),el('p',l.goal));board.append(head);
 const steps=el('div',null,'field-steps');for(let i=0;i<4;i++){const n=el('span',(i+1)+' · '+l.phases[i]);n.dataset.state=i===stage?'active':i<stage?'done':'locked';steps.append(n);}board.append(steps);
 const brief=el('details',null,'field-brief');brief.open=true;brief.append(el('summary','Odprawa i kryteria oceny'),el('p',files['/evidence/'+(stage+1)+'-reference.txt']),el('p',files['/evidence/brief-'+(stage+1)+'.txt']));board.append(brief);
 if(d.case)board.append(el('code','CASE: '+d.case,'field-case'));
 const live=el('p','', 'field-status');live.setAttribute('role','status');
 const grid=el('div',null,'field-grid');
 const card=(title,id,body=[])=>{const n=el('article',null,'field-card');n.append(el('strong',title));if(id)n.append(el('code',id));n.append(...body);return n};
 function shell(cmd){const input=document.getElementById('cmd');if(input){input.value=cmd;input.focus({preventScroll:true});}}
 const selected=new Set();
 function choose(n,id,update){const b=btn('Oznacz',()=>{selected.has(id)?selected.delete(id):selected.add(id);const yes=selected.has(id);b.setAttribute('aria-pressed',String(yes));n.dataset.selected=String(yes);b.textContent=yes?'Usuń oznaczenie':'Oznacz';update();});b.setAttribute('aria-pressed','false');n.append(b);}
 function ordered(cards,title,details){const order=[],list=el('div',null,'field-order');function paint(){list.replaceChildren();if(!order.length)list.append(el('small','Brak czynności'));for(const [i,c] of order.entries()){const item=el('div',null,'field-order-item');item.append(el('span',(i+1)+'. '+title(c)),btn('↑',()=>{if(i>0){[order[i-1],order[i]]=[order[i],order[i-1]];paint();}}),btn('↓',()=>{if(i<order.length-1){[order[i+1],order[i]]=[order[i],order[i+1]];paint();}}),btn('Usuń',()=>{order.splice(i,1);paint();}));list.append(item);}live.textContent='Czynności w planie: '+order.length;}for(const c of cards){const n=card(title(c),c.id,[el('p',details(c))]);n.append(btn('Dodaj do planu',()=>{if(!order.includes(c)){order.push(c);paint();}}));grid.append(n);}board.append(grid,el('h4','Twój plan'),list,live);paint();return order;}
 switch(d.kind){
 case 'scene':{
  board.append(el('p','Zakres: '+d.zone+' · '+d.scope));
  grid.classList.add('field-scene');
  const update=()=>{live.textContent='Oznaczone stanowiska: '+selected.size;};
  for(const c of d.cards){const n=card(c.name,c.id,[el('span','Strefa '+c.zone,'field-tag'),el('p',c.asset),el('small','Stan: '+c.condition)]);n.dataset.zone=c.zone;n.style.gridColumn=String(c.x+1);n.style.gridRow=String(c.y+1);choose(n,c.id,update);grid.append(n);}
  board.append(grid,live);update();break;
 }
 case 'sequence':{
  const order=ordered(d.cards,c=>c.action,c=>c.description+' · wymagane: '+(c.requires||'brak'));
  board.append(btn('Sprawdź zależności planu',()=>{const done=new Set();let missing=0;for(const c of order){if(c.requires&&!c.requires.split('+').every(x=>done.has(x)))missing++;done.add(c.action);}live.textContent='Niespełnione zależności: '+missing+' · liczba czynności: '+order.length;}));break;
 }
 case 'volatile':{
  const ram=el('progress');ram.max=d.volatile;ram.value=d.volatile;ram.setAttribute('aria-label','Pamięć ulotna');const disk=el('progress');disk.max=d.persistent;disk.value=d.persistent;disk.setAttribute('aria-label','Dane trwałe');const display=card('Model urządzenia',null,[el('p','Ulotne: '+d.volatile+' jednostek'),ram,el('p','Trwałe: '+d.persistent+' jednostek'),disk]);grid.append(display,card('Mandat',null,[el('p',d.authorised?'Zgoda na konsultację specjalistyczną':'Brak zgody'),el('small',d.policy)]));
  board.append(grid,btn('Symuluj utratę zasilania',()=>{ram.value=0;disk.value=d.persistent;live.textContent='Model: utrata '+d.volatile+' jednostek ulotnych; stan danych trwałych nie zmienia się automatycznie.';}),btn('Przywróć model',()=>{ram.value=d.volatile;disk.value=d.persistent;live.textContent='Stan wyjściowy modelu przywrócony.';}),live);break;
 }
 case 'custody':{
  board.append(el('p','Oczekiwana plomba: '+d.seal));const order=ordered(d.cards,c=>c.from+' → '+c.to,c=>'t='+c.time+' · '+c.seal+' · podpis: '+c.signed);
  board.append(btn('Odtwórz przekazania',()=>{let holder='COLLECTOR',last=-1,breaks=0;for(const c of order){if(c.from!==holder||c.time<last||c.seal!==d.seal||!c.signed)breaks++;holder=c.to;last=c.time;}live.textContent='Niespójności w symulacji: '+breaks+' · wpisy: '+order.length;}));break;
 }
 case 'triage':{
  board.append(el('p',d.notice+' · '+d.revision,'field-notice'));
  const facts=[['Potwierdzenie zdarzenia',d.confirmed],['Zakres chroniony',d.restricted],['Istotny wpływ',d.impact]];
  for(const [name,value] of facts)grid.append(card(name,null,[el('p',value?'TAK':'NIE')]));
  board.append(grid);const choices=[{name:facts[0][0],value:facts[0][1]},{name:facts[1][0],value:facts[1][1]},{name:facts[2][0],value:facts[2][1]}];const tree=el('div',null,'field-tree');let branch=0,steps=[];
  function paint(){tree.replaceChildren();for(const t of steps)tree.append(el('span',t,'field-branch'));if(branch<0){tree.append(el('strong','Ścieżka przejścia zakończona. Opracuj decyzję zgodnie z odprawą.'));return;}const q=choices[branch];tree.append(el('h4',q.name+'?'));for(const v of [true,false])tree.append(btn(v?'TAK':'NIE',()=>{steps.push(q.name+': '+(v?'TAK':'NIE'));branch=branch===0?(v?1:-1):branch===1?(v?-1:2):-1;paint();}));}
  board.append(tree,btn('Rozpocznij drzewo od nowa',()=>{branch=0;steps=[];paint();}));paint();break;
 }
 case 'risk':{
  const matrix=el('div',null,'field-risk-matrix');let trial=null;
  function paint(){matrix.replaceChildren();matrix.append(el('span','P×S'));for(let i=1;i<=5;i++)matrix.append(el('span',String(i)));for(let y=5;y>=1;y--){matrix.append(el('span',String(y)));for(let x=1;x<=5;x++){const c=el('span',String(x*y));c.dataset.acceptable=String(x*y<=d.limit);c.dataset.current=String(x===d.likelihood&&y===d.impact);c.dataset.trial=String(trial&&x===trial.likelihood&&y===trial.impact);matrix.append(c);}}}
  board.append(el('p','Próg: '+d.limit+' · stan bazowy '+d.likelihood+' × '+d.impact),matrix);
  for(const c of d.cards){const n=card(c.name,c.id,[el('p','P '+c.likelihood+' · S '+c.impact+' · koszt '+c.cost),btn('Symuluj kontrolę',()=>{trial=c;paint();live.textContent='Ryzyko rezydualne: '+(c.likelihood*c.impact)+' · koszt '+c.cost;})]);grid.append(n);}board.append(grid,live);paint();break;
 }
 case 'report':{
  ordered(d.cards,c=>c.name,c=>'t='+c.minute+' · '+c.source+' · '+c.type);break;
 }
 case 'dock':{
  board.append(el('p','Zlecenie źródła: '+d.sourceSerial+' · wymagana pojemność celu ≥ '+d.sourceCapacity));
  const ports={SOURCE:null,TARGET:null};let mode=null;const panel=el('div',null,'field-dock');
  for(const bank of ['SOURCE','TARGET']){const group=el('div',null,'field-bank');group.append(el('h4',bank));for(const c of d.cards.filter(c=>c.bank===bank)){const p=btn(c.port+' · '+c.serial+' · '+c.capacity+' · '+(c.authorised?'zgoda':'brak zgody'),()=>{ports[bank]=c;for(const b of group.querySelectorAll('button'))b.setAttribute('aria-pressed','false');p.setAttribute('aria-pressed','true');});p.setAttribute('aria-pressed','false');p.dataset.port=c.port;group.append(p);}panel.append(group);}
  const modeGroup=el('div',null,'field-mode');for(const m of ['RO','RW']){const b=btn(m,()=>{mode=m;for(const n of modeGroup.querySelectorAll('button'))n.setAttribute('aria-pressed','false');b.setAttribute('aria-pressed','true');});b.setAttribute('aria-pressed','false');modeGroup.append(b);}
  board.append(panel,modeGroup,btn('Symuluj połączenie',()=>{if(!ports.SOURCE||!ports.TARGET||!mode){live.textContent='Uzupełnij oba porty i tryb.';return;}const warnings=[];if(ports.SOURCE.serial!==d.sourceSerial)warnings.push('inne źródło');if(!ports.TARGET.authorised)warnings.push('brak zgody celu');if(ports.TARGET.capacity<ports.SOURCE.capacity)warnings.push('za mała pojemność');if(mode!=='RO')warnings.push('źródło nie jest tylko do odczytu');live.textContent=warnings.length?'ALARM: '+warnings.join('; '):'Warunki modelu spełnione; niezależna próba nadal wymagana.';live.dataset.valid=String(!warnings.length);}),live);break;
 }
 case 'media':{
  board.append(el('p','Wymagany porządek: '+d.requested.join(' → ')));
  ordered(d.cards,c=>c.connector,c=>c.metadata+' · '+c.capacity+' · '+c.serial);break;
 }
 case 'writecheck':{
  board.append(el('p',d.test+' · deklarowany tryb '+d.reportedMode));
  for(const p of [d.before,d.after]){const output=el('code','Nie obliczono','field-hash');const n=card(p.split('/').pop(),null,[btn('Oblicz SHA-256',async()=>{try{const bytes=await crypto.subtle.digest('SHA-256',new TextEncoder().encode(files[p]));output.textContent=Array.from(new Uint8Array(bytes),b=>b.toString(16).padStart(2,'0')).join('');}catch(e){output.textContent=e.message;}}),output,btn('Otwórz SHA-256 w konsoli',()=>shell('sha256sum '+p))]);grid.append(n);}board.append(grid);break;
 }
 case 'range':{
  board.append(el('p','Zlecenie: offset '+d.offset+' · długość '+d.length+' bajtów. Wybierz zakres w modelu.'));
  const a=el('input');a.type='number';a.min=0;a.max=d.size-1;a.value=0;a.setAttribute('aria-label','Próbny offset');const len=el('input');len.type='number';len.min=1;len.max=d.size;len.value=1;len.setAttribute('aria-label','Próbna długość');
  const mem=el('div',null,'field-memory');function paint(){mem.replaceChildren();const x=Number(a.value),n=Number(len.value);for(const [i,b] of hexbytes(d.hex).entries()){const cell=el('div',null,'field-byte');cell.append(el('small',String(i)),el('code',b));cell.dataset.selected=String(i>=x&&i<x+n);mem.append(cell);}live.textContent='Próba: '+x+'–'+(x+n-1)+(x>=0&&n>0&&x+n<=d.size?' · zakres w obrazie':' · zakres poza obrazem');}
  a.addEventListener('input',paint);len.addEventListener('input',paint);board.append(card('Zakres odczytu',null,[a,len]),mem,live,btn('Odczytaj próbkę w konsoli',()=>shell('cat /evidence/disk-sample.hex')));paint();break;
 }
 default:throw Error('Nieobsługiwane stanowisko');
 }
 const actions=el('div',null,'field-actions');actions.append(btn('Odczytaj dane w konsoli',()=>shell('cat '+path)),btn('Reset symulacji',()=>{const next=board.nextSibling;board.remove();render(mission,stage,files,root,next);}));board.append(actions);root.insertBefore(board,before);
}
window.GenesisFieldSim=Object.freeze({labs,render,questions:Object.fromEntries(Object.entries(labs).map(([m,l])=>[m,l.phases.map((p,i)=>p+'. Złóż raport zgodny z odprawą etapu '+(i+1)+'.')]))});
})();
