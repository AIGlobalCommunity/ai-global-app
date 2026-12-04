window.genesisDedupWorkbench=function(files,stage){
 const e=(tag,txt)=>{const a=document.createElement(tag);if(txt)a.textContent=txt;return a};
 const btn=(txt,fn)=>{const a=e('button',txt);a.type='button';a.onclick=fn;return a};
 const read=path=>files[path]?.trim().split(/\r?\n/).slice(1).map(l=>l.split(';'))||[];
 const left=read('02-eksport-lewy.csv'),right=read('03-eksport-prawy.csv');
 const inspect=e('section');inspect.append(e('h3','Zszywacz eksportów'));let target=null;
 inspect.setAnswerTarget=input=>{target=input};
 const submit=value=>{if(target){target.value=value;target.focus()}};
 const panes=e('div');panes.style.cssText='display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,16rem),1fr));gap:.5rem';
 const selected={a:null,b:null};const pairs=new Map();const buttons=[];
 const pairStatus=e('p');pairStatus.setAttribute('role','status');
 const stitched=e('ul');const use=btn('Wstaw pary do odpowiedzi',()=>submit([...pairs].sort((a,b)=>a[0].localeCompare(b[0],'en')).map(([a,b])=>a+'='+b).join(',')));
 function refresh(){
  for(const {side,id,button} of buttons){
   button.disabled=side==='a'?pairs.has(id):[...pairs.values()].includes(id);
   button.setAttribute('aria-pressed',String(selected[side]===id));
  }
  pairStatus.textContent='Wybrane: '+(selected.a||'—')+' i '+(selected.b||'—')+' · połączone pary: '+pairs.size;
  stitched.replaceChildren();
  for(const [a,b] of pairs){const li=e('li');li.append(e('span',a+' = '+b+' '),btn('Rozłącz '+a+' i '+b,()=>{pairs.delete(a);refresh()}));stitched.append(li)}
  use.disabled=!pairs.size;
 }
 function choose(side,id){
  selected[side]=selected[side]===id?null:id;
  if(selected.a&&selected.b){pairs.set(selected.a,selected.b);selected.a=null;selected.b=null;}
  refresh();
 }
 for(const [side,title,rows] of [['a','Eksport A',left],['b','Eksport B',right]]){
  const section=e('section');section.append(e('h4',title));
  for(const [id,number,digest,key,seal] of rows){
   const line=e('p');line.style.overflowWrap='anywhere';
   if(stage===1){
    const b=btn(id,()=>choose(side,id));buttons.push({side,id,button:b});line.append(b);
   }else line.append(e('strong',id));
   line.append(e('span',' · nr '+number+' · skrót '+digest+' · odcisk '+key+' · '+seal));section.append(line)
  }
  panes.append(section);
 }
 inspect.append(panes);
 if(stage===1)inspect.append(pairStatus,stitched,use);
 if(stage===2&&files['04-rejestr-osob.csv']){
  const byPerson=new Map();
  for(const [key,name,role,authorized] of read('04-rejestr-osob.csv')){
   if(!byPerson.has(name))byPerson.set(name,{role,keys:[],allowed:authorized});
   byPerson.get(name).keys.push(key);
  }
  const tally=e('fieldset');tally.append(e('legend','Kworum osób, nie kluczy'));
  const checked=new Map();const total=e('p');total.setAttribute('role','status');
  const get=()=>[...checked].reduce((a,[name,role])=>{a[role]++;return a;},{W:0,A:0});
  for(const [name,row] of [...byPerson].sort()){
   const p=e('p'),label=e('label'),b=e('input');b.type='checkbox';b.name='quorum-person';b.value=name;
   b.onchange=()=>{if(b.checked)checked.set(name,row.role);else checked.delete(name);const t=get();total.textContent='Wybrane osoby · W: '+t.W+' · A: '+t.A;};
   label.append(b,e('span',name+' · rola '+row.role+' · PROD: '+row.allowed+' · '+row.keys.join(', ')));p.append(label);tally.append(p)
  }
  total.textContent='Wybrane osoby · W: 0 · A: 0';
  inspect.append(tally,total,btn('Wstaw licznik osób do odpowiedzi',()=>{const t=get();submit('W='+t.W+'|A='+t.A)}));
 }
 if(stage===3&&files['05-raport.txt']){
  const n=e('input');n.type='number';n.inputMode='numeric';n.min='0';n.step='1';
  const label=e('label','O ile stary raport zawyżył wynik audytu? ');label.append(n);
  const output=e('p');output.setAttribute('role','status');
  const decide=code=>{if(!n.value.trim()||!Number.isInteger(Number(n.value))||Number(n.value)<0){output.textContent='Wpisz nieujemną liczbę całkowitą.';return;}submit(code+'|'+Number(n.value));};
  inspect.append(e('h4','Korekta raportu'),e('p',files['05-raport.txt']),label,btn('Dopuść',()=>decide('DOPUSC')),btn('Wstrzymaj',()=>decide('WSTRZYMAJ')),output)
 }
 refresh();return inspect
};
window.genesisContinuityWorkbench=function(files,stage){
 const e=(tag,txt)=>{const a=document.createElement(tag);if(txt)a.textContent=txt;return a};
 const button=(txt,fn)=>{const a=e('button',txt);a.type='button';a.onclick=fn;return a};
 const read=path=>files[path]?.trim().split(/\r?\n/).slice(1).map(l=>l.split(';'))||[];
 const log=read('02-rejestr-ciaglosci.csv'),points=read('03-punkty-odzysku.csv');
 const wrap=e('section');wrap.append(e('h3','Odtwarzacz ciągłości'));
 const rail=e('ol');rail.style.cssText='display:flex;flex-wrap:wrap;list-style:none;padding:0;gap:.35rem';
 const position=e('progress');position.max=log.length;position.setAttribute('aria-label','Pozycja w rejestrze');
 const live=e('p');live.setAttribute('role','status');
 const markLine=e('p');markLine.setAttribute('role','status');
 let current=0,last=null,recheck=null,target=null;
 const choice=[];let before=null,after=null,sendBoundary=null;
 wrap.setAnswerTarget=input=>{target=input};
 const send=value=>{if(target){target.value=value;target.focus()}};
 function draw(){
  const [id,prev,scope,seal,witness]=log[current];position.value=current+1;
  live.textContent=(current+1)+'/'+log.length+' · '+id+' · poprzednik: '+prev+' · '+scope+' · pieczęć: '+seal+' · potwierdzenie: '+witness;
  choice.forEach((b,i)=>b.setAttribute('aria-current',i===current?'step':'false'));
  if(before)before.disabled=current===0;if(after)after.disabled=current===log.length-1;
  markLine.textContent='Ostatni zaufany: '+(last||'nieoznaczony')+' · pierwszy do ponownej weryfikacji: '+(recheck||'nieoznaczony');
  if(sendBoundary)sendBoundary.disabled=!last||!recheck||last===recheck;
 }
 log.forEach((row,i)=>{const item=e('li'),b=button((i+1)+'. '+row[0],()=>{current=i;draw()});choice.push(b);item.append(b);rail.append(item)});
 before=button('← Poprzedni wpis',()=>{current=Math.max(0,current-1);draw()});
 after=button('Następny wpis →',()=>{current=Math.min(log.length-1,current+1);draw()});
 wrap.append(rail,position,before,after,live);
 if(stage===1){
  const keep=button('Oznacz ostatni zaufany',()=>{last=log[current][0];draw()});
  const reopen=button('Oznacz pierwszy do sprawdzenia',()=>{recheck=log[current][0];draw()});
  sendBoundary=button('Wstaw granicę do odpowiedzi',()=>send(last+'|'+recheck));
  wrap.append(keep,reopen,markLine,sendBoundary);
 }
 if(stage===2&&points.length){
  const plan=[];const output=e('p');output.setAttribute('role','status');
  const use=button('Wstaw kolejność do odpowiedzi',()=>send(plan.join('>')));
  const clear=button('Wyczyść kolejność',()=>{plan.length=0;update()});
  const undo=button('Cofnij ostatni krok',()=>{plan.pop();update()});
  function put(action){if(plan.length<4)plan.push(action);update()}
  function update(){output.textContent='Plan: '+(plan.join(' → ')||'brak')+' ('+plan.length+'/4)';use.disabled=plan.length!==4;undo.disabled=!plan.length;clear.disabled=!plan.length}
  const actions=e('div');
  for(const [code,label] of [['IZOLUJ','Izoluj'],['ODTWORZ','Odtwórz odcinek'],['ZWERYFIKUJ','Zweryfikuj'],['WZNOW','Wznów publikację']])actions.append(button(label,()=>put(code)));
  const candidates=e('ul');candidates.style.cssText='padding:0;list-style:none;display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,14rem),1fr));gap:.5rem';
  for(const [id,base,start,end,scope,seal,sources] of points){
   const item=e('li');item.style.cssText='border:1px solid currentColor;padding:.5rem;overflow-wrap:anywhere';
   item.append(e('p',id+' · baza '+base+' · '+start+' do '+end+' · '+scope+' · '+seal+' · '+sources),button('Dodaj '+id,()=>put(id)));candidates.append(item)
  }
  wrap.append(e('h3','Zbuduj procedurę naprawczą'),actions,candidates,output,undo,clear,use);update()
 }
 if(stage===3&&files['04-proba-odbiorowa.txt']){
  wrap.append(e('h3','Próba odbiorowa'),e('p',files['04-proba-odbiorowa.txt']),
   button('Wznów na wskazanym wpisie',()=>send('WZNOW|'+log[current][0])),
   button('Wstrzymaj: odtworzenie',()=>send('WSTRZYMAJ|ODTWORZENIE')),
   button('Wstrzymaj: audyt',()=>send('WSTRZYMAJ|AUDYT')));
 }
 draw();return wrap
};
window.genesisFullEvidence=function(files,stage,solvedPacks){
 const el=(tag,txt)=>{const a=document.createElement(tag);if(txt)a.textContent=txt;return a};
 const data=files['02-stol-audytowy.csv'].trim().split(/\r?\n/).slice(1).map(l=>{
  const [id,issuer,coverage,cost,access,seal,age]=l.split(';');
  return {id,issuer,tags:coverage.split('+'),cost:Number(cost),access,seal,age:Number(age)}
 });
 const phase=stage===1?1:2;
 const withdrawn=phase===2?files['03-odbiorca.txt'].match(/\bD\d{2}\b/)?.[0]:null;
 const labels={P:'pochodzenie',S:'skrót',U:'upoważnienie',C:'ciągłość',R:'brak unieważnienia'};
 const accessLabels={PUBLICZNY:'Publiczny',UMOWA:'Audytor z umową',WEWNETRZNY:'Tylko wewnętrzny',INNY_ODBIORCA:'Inny odbiorca'};
 const chosen=new Set(stage>=3?(solvedPacks?.[1]||'').split('+').filter(Boolean):[]);
 const before=(solvedPacks?.[0]||'').split('+').filter(Boolean);
 const panel=el('section');let target;
 panel.setAnswerTarget=input=>{target=input};
 const audience=el('p',phase===1?'Odbiorca: publiczny · maksymalnie 3 karty.':'Odbiorca: audytor z umową · wycofana karta: '+withdrawn+'.');
 const box=el('fieldset');box.style.cssText='display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,14rem),1fr));gap:.5rem';
 const legend=el('legend','Stół audytowy · 17 kart');box.append(legend);
 const label=el('label','Pokaż karty według zakresu: ');
 const filter=el('select');for(const [value,name] of [['*','Wszystkie'],...Object.entries(accessLabels)]){const o=el('option',name);o.value=value;filter.append(o);}label.append(filter);
 const status=el('p');status.setAttribute('role','status');
 const compare=el('p');
 const use=el('button','Wstaw zaznaczone ID do odpowiedzi');use.type='button';
 const cards=[];
 const sum=ids=>data.filter(r=>ids.includes(r.id)).reduce((acc,r)=>acc+r.cost,0);
 function refresh(){
  const ids=[...chosen].sort();const picked=data.filter(x=>chosen.has(x.id));
  const names=Object.keys(labels).filter(t=>picked.some(x=>x.tags.includes(t))).map(t=>labels[t]);
  const alerts=[];
  if(ids.length>3)alerts.push('maksymalnie trzy karty');
  if(picked.some(x=>x.access!=='PUBLICZNY'&&!(phase===2&&x.access==='UMOWA')))alerts.push('karta spoza zakresu odbiorcy');
  if(picked.some(x=>x.seal!=='OK'))alerts.push('nieważna pieczęć');
  if(picked.some(x=>x.age>24))alerts.push('dowód starszy niż 24 h');
  const ps=picked.filter(x=>x.tags.includes('P'));const us=picked.filter(x=>x.tags.includes('U'));
  if(ps.length&&us.length&&!ps.some(p=>us.some(u=>u.issuer!==p.issuer)))alerts.push('P i U od tego samego wystawcy');
  status.textContent='Koszt ujawnienia: '+sum(ids)+' · Pokrycie: '+names.length+'/5 ('+(names.join(', ')||'brak')+')'+(alerts.length?' · Uwaga: '+alerts.join('; '):'');
  if(before.length){const out=before.filter(id=>!chosen.has(id)),added=ids.filter(id=>!before.includes(id));compare.textContent='Potwierdzony pakiet publiczny: '+before.join(' + ')+' (koszt '+sum(before)+'). '+(ids.length?'Usunięte względem niego: '+(out.join(', ')||'brak')+'; dodane: '+(added.join(', ')||'brak')+'.':'Zaznacz karty, by porównać pakiety.');}
  use.disabled=!ids.length;
 }
 for(const row of data){
  const card=el('label');card.style.cssText='display:grid;grid-template-columns:auto minmax(0,1fr);align-content:start;align-items:start;gap:.45rem;padding:.5rem;border:1px solid currentColor;border-radius:.35rem;overflow-wrap:anywhere';
  const check=el('input');check.type='checkbox';check.name='evidence-card';check.value=row.id;check.disabled=withdrawn===row.id;check.checked=chosen.has(row.id);check.style.cssText='width:auto;min-width:0;margin:.15rem';
  const copy=el('span');copy.append(el('strong',row.id+' · '+row.issuer),el('span',' · '+row.tags.join('+')+' · koszt '+row.cost),el('span',' · '+(check.disabled?'WYCOFANA':accessLabels[row.access]+' / '+row.seal+' / '+row.age+' h')));
  check.onchange=()=>{if(check.checked)chosen.add(row.id);else chosen.delete(row.id);refresh()};
  card.append(check,copy);box.append(card);cards.push({card,access:row.access});
 }
 filter.onchange=()=>{for(const r of cards)r.card.style.display=(filter.value==='*'||filter.value===r.access)?'grid':'none';};
 use.onclick=()=>{if(!target)return;target.value=[...chosen].sort().join('+');target.focus()};
 panel.append(el('h3','Pełny audyt · CR-006'),audience,label,box,status);
 if(before.length)panel.append(compare);
 if(stage<=2)panel.append(use);refresh();return panel;
};
window.genesisEvidencePack=function(files,stage){
 const create=(tag,txt)=>{const a=document.createElement(tag);if(txt)a.textContent=txt;return a};
 const data=files['02-karty-pakietu.csv'].trim().split(/\r?\n/).slice(1).map(l=>{
  const [id,issuer,coverage,cost,access,seal]=l.split(';');
  return {id,issuer,tags:coverage.split('+'),cost:Number(cost),access,seal}
 });
 const withdrawn=stage>=2?files['03-zmiana.txt'].match(/\bE\d{2}\b/)?.[0]:null;
 const panel=create('section');const wrap=create('fieldset');wrap.style.cssText='display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,14rem),1fr));gap:.5rem';
 const legend=create('legend','Stół dowodowy');
 const chosen=new Set();const output=create('p');output.setAttribute('role','status');
 const use=create('button','Wstaw zaznaczone ID do odpowiedzi');use.type='button';
 const tokens={P:'pochodzenie',S:'skrót',U:'upoważnienie',C:'ciągłość'};
 let target=null;panel.setAnswerTarget=input=>{target=input};
 function refresh(){
  const selected=data.filter(x=>chosen.has(x.id));
  const names=Object.keys(tokens).filter(t=>selected.some(x=>x.tags.includes(t))).map(t=>tokens[t]);
  const alerts=[];
  if(selected.some(x=>x.access!=='PUBLICZNY'))alerts.push('jest dokument wewnętrzny');
  if(selected.some(x=>x.seal!=='OK'))alerts.push('jest nieważna pieczęć');
  const ps=selected.filter(x=>x.tags.includes('P'));const us=selected.filter(x=>x.tags.includes('U'));
  if(ps.length&&us.length&&!ps.some(p=>us.some(u=>u.issuer!==p.issuer)))alerts.push('pochodzenie i upoważnienie mają wspólnego wystawcę');
  output.textContent='Koszt ujawnienia: '+selected.reduce((sum,c)=>sum+c.cost,0)+' · Pokrycie: '+(names.join(', ')||'brak')+(alerts.length?' · Uwaga: '+alerts.join('; '):'');
  use.disabled=!selected.length;
 }
 wrap.append(legend);
 for(const row of data){
  const card=create('label');card.style.cssText='display:grid;grid-template-columns:auto minmax(0,1fr);align-content:start;align-items:start;gap:.45rem;padding:.5rem;border:1px solid currentColor;border-radius:.35rem;overflow-wrap:anywhere';
  const check=create('input');check.type='checkbox';check.name='evidence-card';check.value=row.id;check.disabled=withdrawn===row.id;check.style.cssText='width:auto;min-width:0;margin:.15rem';
  const textBox=create('span');textBox.append(create('strong',row.id+' · '+row.issuer),create('span',' · '+row.tags.join('+')+' · koszt '+row.cost),create('span',' · '+(check.disabled?'WYCOFANA':row.access+' / '+row.seal)));
  check.onchange=()=>{if(check.checked)chosen.add(row.id);else chosen.delete(row.id);refresh()};
  card.append(check,textBox);wrap.append(card);
 }
 use.onclick=()=>{if(!target)return;target.value=[...chosen].sort().join('+');target.focus()};
 panel.append(create('p',stage===1?'Wybierz karty, które audytor może dostać. Licznik reaguje na Twój wybór.':stage===2?'Odtwórz pakiet od nowa. Karta '+withdrawn+' została wycofana.':'Sprawdź koszt pakietu po wycofaniu i porównaj go z limitem odbiorcy.'),wrap,output);
 if(stage<=2)panel.append(use);refresh();return panel
};
window.genesisClockToUtc=function(firstUtc,lastUtc,firstTick,lastTick,tick){
 const values=[firstUtc,lastUtc,firstTick,lastTick,tick];
 if(!values.every(Number.isSafeInteger)||firstUtc>=lastUtc||firstTick>=lastTick||tick<firstTick||tick>lastTick)return null;
 return firstUtc+(tick-firstTick)*(lastUtc-firstUtc)/(lastTick-firstTick)
};
window.genesisClockWorkbench=function(csv){
 const points=csv.trim().split(/\r?\n/).slice(1).map(l=>l.split(',').map(Number));
 const node=(name,txt)=>{const a=document.createElement(name);if(txt)a.textContent=txt;return a};
 const panel=node('section');panel.className='clock-workbench';panel.append(node('h3','Stanowisko kalibracji UTC'));
 const explain=node('p','Wybierz zegar i podaj odczyt z rejestru. Narzędzie przelicza czas między dwoma impulsami, uwzględniając tempo pracy zegara.');
 const source=node('select');for(const code of ['A','B']){const opt=node('option',code);opt.value=code;source.append(opt)}
 const selector=node('label','Zegar lokalny ');selector.append(source);
 const tick=node('input');tick.type='number';tick.step='1';tick.inputMode='numeric';
 const measure=node('label','Odczyt [ms] ');measure.append(tick);
 const output=node('p');output.setAttribute('role','status');
 const button=node('button','Przelicz na UTC');button.type='button';
 function convert(){
  if(!tick.value.trim()||points.length!==2||points.some(row=>row.length!==3)){output.textContent='Wpisz odczyt z rejestru.';return}
  const i=source.value==='A'?1:2;
  const utc=window.genesisClockToUtc(points[0][0],points[1][0],points[0][i],points[1][i],Number(tick.value));
  if(utc===null){output.textContent='Odczyt musi być liczbą całkowitą między impulsami kalibracji.';return}
  output.textContent='UTC: '+(Number.isInteger(utc)?utc:utc.toFixed(3))+' ms';
 }
 button.onclick=convert;tick.addEventListener('keydown',e=>{if(e.key==='Enter'){e.preventDefault();convert()}});
 panel.append(explain,selector,measure,button,output);return panel
};
window.genesisManifestInspector=function(files,stage,solvedPacks){
 if(files['02-eksport-lewy.csv'])return window.genesisDedupWorkbench(files,stage??1);
 if(files['02-rejestr-ciaglosci.csv'])return window.genesisContinuityWorkbench(files,stage??1);
 if(files['02-stol-audytowy.csv'])return window.genesisFullEvidence(files,stage??1,solvedPacks);
 if(files['02-karty-pakietu.csv'])return window.genesisEvidencePack(files,stage??1);
 if(files['02-impulsy-kalibracji.csv'])return window.genesisClockWorkbench(files['02-impulsy-kalibracji.csv']);
 const panel=document.createElement('section'),button=document.createElement('button'),output=document.createElement('pre');
 button.type='button';button.textContent='Oblicz SHA-256 · payload.txt (UTF-8, z końcowym LF)';
 button.onclick=async()=>{try{const bytes=new TextEncoder().encode(files['payload.txt']);const hash=new Uint8Array(await crypto.subtle.digest('SHA-256',bytes));output.textContent=Array.from(hash,x=>x.toString(16).padStart(2,'0')).join('')}catch{output.textContent='Obliczenie skrótu nie powiodło się.'}};
 output.setAttribute('role','status');panel.append(button,output);return panel;
};
