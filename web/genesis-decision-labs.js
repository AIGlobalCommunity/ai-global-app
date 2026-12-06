(()=>{'use strict';
const labs={
 88:{title:'Evidence Cartographer',accent:'#22d3ee',goal:'Zaplanować selektywną analizę obrazu śledczego w ograniczonym budżecie, zbadać różnice bitowe, zinterpretować granice partycji i sprawdzić integralność kopii.',phases:['Budżet dowodowy','Mikroskop bitowy','Granice obrazu','Kontrola integralności']},
 89:{title:'Hypothesis Lab',accent:'#e879f9',goal:'Porównać hipotezy o uszkodzeniu rekordu, odtworzyć brakujący bajt, potwierdzić wynik niezależnym skrótem i ograniczyć raport do adekwatnych informacji.',phases:['Eksperyment rozstrzygający','Rekonstrukcja z parzystości','Ślepa weryfikacja','Raport ograniczony do celu']},
 90:{title:'Joint Accord',accent:'#fbbf24',goal:'Skoordynować fikcyjne zespoły, wyznaczyć bezkolizyjny harmonogram, zmienić go po cofnięciu zgody i bezpiecznie przekazać minimalny zakres informacji.',phases:['Plan współdziałania','Nowa decyzja koordynatora','Minimalny pakiet informacji','Odbiór i wstrzymanie']}
};
const el=(tag,text,cls)=>{const n=document.createElement(tag);if(text!=null)n.textContent=text;if(cls)n.className=cls;return n};
const button=(text,action)=>{const b=el('button',text);b.type='button';b.addEventListener('click',action);return b};
const bytes=s=>s.match(/../g).map(v=>parseInt(v,16)),hex=arr=>arr.map(x=>x.toString(16).padStart(2,'0')).join(' ');
const coverage=c=>['Rozruch','Dziennik','Alokacja'].filter((_,i)=>c&(1<<i)).join(' + ');
function render(mission,stage,files,root){
 const l=labs[mission];if(!l||!files||stage>=4)return;
 const path='/evidence/decision-'+(stage+1)+'.json';
 if(!files[path])return;
 const d=JSON.parse(files[path]),board=el('section',null,'decision-lab');
 board.dataset.kind=d.kind;board.style.setProperty('--decision-accent',l.accent);
 const header=el('div',null,'decision-head');header.append(el('small','GENESIS / STANOWISKO DECYZYJNE · OP'+mission),el('h3',l.phases[stage]),el('p',l.goal));board.append(header);
 const steps=el('div',null,'decision-steps');for(let i=0;i<4;i++){const n=el('span',(i+1)+' · '+l.phases[i]);n.dataset.state=i===stage?'active':i<stage?'done':'locked';steps.append(n);}board.append(steps);
 const brief=el('details',null,'decision-brief');brief.open=true;brief.append(el('summary','Odprawa i kryteria oceny'),el('p',files['/evidence/'+(stage+1)+'-reference.txt']),el('p',files['/evidence/brief-'+(stage+1)+'.txt']));board.append(brief);
 if(d.case)board.append(el('code','CASE: '+d.case,'decision-case'));
 const live=el('p','', 'decision-status');live.setAttribute('role','status');
 const grid=el('div',null,'decision-grid');const card=(c,body)=>{const n=el('article',null,'decision-card');if(c.name)n.append(el('strong',c.name));if(c.id)n.append(el('code',c.id));n.append(...body);return n};
 const selected=new Set();
 function select(n,c,update){const b=button('Wybierz',()=>{selected.has(c.id)?selected.delete(c.id):selected.add(c.id);const yes=selected.has(c.id);n.dataset.selected=String(yes);b.setAttribute('aria-pressed',String(yes));b.textContent=yes?'Usuń wybór':'Wybierz';update();});b.setAttribute('aria-pressed','false');n.append(b);}
 function shell(command){const input=document.getElementById('cmd');if(input){input.value=command;input.focus({preventScroll:true});}}
 switch(d.kind){
 case 'budget':{
  const meter=el('progress');meter.max=d.budget;meter.value=0;meter.setAttribute('aria-label','Wykorzystany budżet');
  const metrics=el('div',null,'decision-meter');metrics.append(el('strong','Budżet: '+d.budget+' jednostek'),meter,live);board.append(metrics);
  const update=()=>{const chosen=d.cards.filter(c=>selected.has(c.id)),cost=chosen.reduce((a,c)=>a+c.cost,0),value=chosen.reduce((a,c)=>a+c.value,0),cover=chosen.reduce((a,c)=>a|c.coverage,0);meter.value=Math.min(cost,d.budget);live.dataset.valid=String(cost<=d.budget&&cover===7);live.textContent='Koszt '+cost+'/'+d.budget+' · wartość '+value+' · pokrycie: '+(coverage(cover)||'brak')+(cost>d.budget?' · PRZEKROCZONO BUDŻET':'');};
  for(const c of d.cards){const n=card(c,[el('p','Koszt '+c.cost+' · wartość '+c.value),el('small',coverage(c.coverage))]);select(n,c,update);grid.append(n);}board.append(grid);update();break;
 }
 case 'bits':{
  const a=bytes(d.original),b=bytes(d.copy),changes=new Set();
  board.append(el('p','Źródło: '+hex(a)),el('p','Kopia: '+hex(b)));
  const display=el('div',null,'decision-bits');
  for(let i=0;i<a.length;i++){const n=el('article',null,'decision-byte');n.append(el('strong','Offset '+i));const row=el('div',null,'decision-bitrow');for(let bit=7;bit>=0;bit--){const key=i+':'+bit;const btn=button(((a[i]>>bit)&1)+'/'+((b[i]>>bit)&1),()=>{changes.has(key)?changes.delete(key):changes.add(key);btn.setAttribute('aria-pressed',String(changes.has(key)));live.textContent='Zaznaczone pozycje: '+changes.size;});btn.setAttribute('aria-label','Offset '+i+' bit '+bit+', źródło '+((a[i]>>bit)&1)+', kopia '+((b[i]>>bit)&1));btn.setAttribute('aria-pressed','false');row.append(btn);}n.append(row);display.append(n);}
  live.textContent='Zaznaczone pozycje: 0';board.append(display,live,button('Odczytaj próbkę w konsoli',()=>shell('cat /evidence/source-hex.txt')));break;
 }
 case 'partition':{
  const track=el('div',null,'decision-partition');const reserved=el('i','Zarezerwowane');reserved.style.width=(100*d.reserved/d.sectors)+'%';track.append(reserved);
  board.append(el('p','Obraz: '+d.sectors+' sektorów. Granice [0, '+(d.sectors-1)+'].'));
  for(const c of d.cards){const n=card(c,[el('code',hex(bytes(c.hex)))]);const start=el('input');start.type='number';start.min=0;start.max=65535;start.placeholder='Start';start.setAttribute('aria-label',c.id+' początek');const count=el('input');count.type='number';count.min=0;count.max=65535;count.placeholder='Długość';count.setAttribute('aria-label',c.id+' długość');n.append(start,count,button('Symuluj zakres',()=>{if(start.value===''||count.value===''){live.textContent='Wpisz własną interpretację nagłówka.';return;}const x=Number(start.value),len=Number(count.value);const valid=Number.isInteger(x)&&Number.isInteger(len)&&x>=d.reserved&&len>0&&x+len<=d.sectors;track.querySelector('.partition-proposal')?.remove();const bar=el('i','', 'partition-proposal');bar.style.left=(100*Math.min(x,d.sectors)/d.sectors)+'%';bar.style.width=(100*Math.max(0,Math.min(len,d.sectors-x))/d.sectors)+'%';bar.dataset.valid=String(valid);track.append(bar);live.textContent='Próba '+c.id+' · zakres '+x+'–'+(x+len-1)+' · '+(valid?'mieści się w obrazie':'narusza ograniczenia');}));grid.append(n);}board.append(grid,track,live);break;
 }
 case 'hash':{
  board.append(el('p','Niezależny manifest SHA-256:'),el('code',d.digest,'decision-hash'));
  for(const c of d.cards){const out=el('code','Nie obliczono','decision-hash');const n=card(c,[el('small',c.length+' bajtów'),button('Oblicz SHA-256',async()=>{try{const data=files[c.path];if(typeof data!=='string')throw Error('Brak pliku');const raw=await crypto.subtle.digest('SHA-256',new TextEncoder().encode(data));out.textContent=Array.from(new Uint8Array(raw),v=>v.toString(16).padStart(2,'0')).join('');}catch(e){out.textContent=e.message;}}),out,button('Otwórz polecenie SHA-256',()=>shell('sha256sum '+c.path))]);grid.append(n);}board.append(grid);break;
 }
 case 'hypothesis':{
  const src=bytes(d.input),observed=bytes(d.observed);board.append(el('p','Próbka kontrolna: '+hex(src)),el('p','Obserwacja: '+hex(observed)),el('p','Maska XOR (HEX): '+hex([d.mask])));
  for(const model of ['REVERSE','XOR']){const result=el('p','Nie uruchomiono eksperymentu','decision-status');const n=card({name:model},[el('p',model==='REVERSE'?'Hipoteza: zmiana kolejności bajtów.':'Hipoteza: XOR każdego bajtu z maską.'),button('Uruchom '+model,()=>{const pred=model==='REVERSE'?src.slice().reverse():src.map(v=>v^d.mask);result.replaceChildren(el('code',hex(pred)),el('small',' Porównaj z obserwacją.'));}),result]);grid.append(n);}board.append(grid);break;
 }
 case 'parity':{
  board.append(el('p','Parzystość referencyjna: '+d.parity.toUpperCase()));
  const strip=el('div',null,'decision-parity');const guess=el('input');guess.type='text';guess.maxLength=2;guess.placeholder='00–FF';guess.setAttribute('aria-label','Hipoteza brakującego bajtu');
  for(const c of d.cards){const n=el('div',null,'decision-card');n.append(el('small','Bajt '+c.position),c.hex==='??'?guess:el('code',c.hex.toUpperCase()));strip.append(n);}
  board.append(strip,button('Sprawdź hipotezę parzystości',()=>{if(!/^[a-f0-9]{2}$/i.test(guess.value)){live.textContent='Wpisz dokładnie dwie cyfry HEX.';return;}const v=d.cards.reduce((sum,c)=>sum^parseInt(c.hex==='??'?guess.value:c.hex,16),0);live.textContent='Parzystość próby: '+hex([v]).toUpperCase()+' · referencja: '+d.parity.toUpperCase();}),live);break;
 }
 case 'disclosure':{
  board.append(el('p',d.purpose));const update=()=>{live.textContent='Wybrane pola raportu: '+selected.size;};
  for(const c of d.cards){const n=card(c,[el('p',c.value)]);select(n,c,update);grid.append(n);}board.append(grid,live);update();break;
 }
 case 'schedule':{
  board.append(el('p',d.notice,'decision-notice'));const starts=d.cards.map(c=>c.earliest);const lanes=el('div',null,'decision-calendar');
  function paint(){lanes.replaceChildren();let collisions=0,invalid=0;for(let i=0;i<d.cards.length;i++){const c=d.cards[i];if(starts[i]<c.earliest||starts[i]+c.duration>c.deadline)invalid++;for(let j=i+1;j<d.cards.length;j++)if(starts[i]<starts[j]+d.cards[j].duration&&starts[j]<starts[i]+c.duration)collisions++;const row=el('div',null,'decision-lane');row.append(el('strong',c.name));for(let slot=0;slot<d.horizon;slot++){const cell=el('span',String(slot));cell.dataset.allowed=String(slot>=c.earliest&&slot<c.deadline);cell.dataset.used=String(slot>=starts[i]&&slot<starts[i]+c.duration);row.append(cell);}lanes.append(row);}live.dataset.valid=String(!collisions&&!invalid);live.textContent='Kolizje: '+collisions+' · naruszenia okna: '+invalid+' · koniec: '+Math.max(...starts.map((s,i)=>s+d.cards[i].duration));}
  for(let i=0;i<d.cards.length;i++){const c=d.cards[i],slider=el('input');slider.type='range';slider.min=0;slider.max=d.horizon-c.duration;slider.value=starts[i];slider.setAttribute('aria-label','Start '+c.name);const label=el('p','Start: '+starts[i]);slider.addEventListener('input',()=>{starts[i]=Number(slider.value);label.textContent='Start: '+starts[i];paint();});grid.append(card(c,[el('p','Czas '+c.duration+' · okno '+c.earliest+'–'+c.deadline),label,slider]));}
  board.append(grid,lanes,live);paint();break;
 }
 case 'ack':{
  board.append(el('p','Wymagana rewizja: '+d.required));for(const c of d.cards){const n=card(c,[el('p','Rewizja: '+c.revision),el('p','Podpis: '+(c.signed?'POTWIERDZONY':'BRAK')),el('p','Decyzja: '+c.decision)]);select(n,c,()=>{live.textContent='Oznaczone potwierdzenia: '+selected.size;});grid.append(n);}board.append(grid,live);break;
 }
 default:throw Error('Nieobsługiwane stanowisko');
 }
 const actions=el('div',null,'decision-actions');actions.append(button('Odczytaj dane w konsoli',()=>shell('cat '+path)),button('Wyczyść próbę',()=>{const next=board.nextSibling;board.remove();render(mission,stage,files,{append:n=>root.insertBefore(n,next)});}));board.append(actions);
 root.append(board);
}
window.GenesisDecisionLabs=Object.freeze({labs,render,questions:Object.fromEntries(Object.entries(labs).map(([m,l])=>[m,l.phases.map((p,i)=>p+'. Złóż raport zgodny z odprawą etapu '+(i+1)+'.')]))});
})();
