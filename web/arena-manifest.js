window.genesisBudgetWorkbench=function(files,stage){
 const d=(tag,t)=>{const a=document.createElement(tag);if(t)a.textContent=t;return a};
 const btn=(t,act)=>{const a=d('button',t);a.type='button';a.onclick=act;return a};
 const panel=d('section');panel.append(d('h3','Dyspozytornia pomiarów · 3 żetony'));
 let target=null;panel.setAnswerTarget=input=>{target=input};const enter=value=>{if(target){target.value=value;target.focus()}};
 const ids=['H1','H2','H3','H4']; const probes=files['02-budzet-proby.csv'].trim().split(/\r?\n/).slice(1).map(l=>l.split(';'));
 const status=d('p');status.setAttribute('role','status');const spent=stage===1?0:1;let armed=null;
 if(stage<=2){
  const tel=files['03-budzet-telemetria.txt']; if(stage===2&&tel)panel.append(d('p',tel));
  const observation=stage===2&&tel?.match(/próba (P\d): (TAK|NIE)/);
  const first=observation?probes.find(row=>row[0]===observation[1]):null;
  const candidates=first?ids.filter((_,i)=>first[i+3]===observation[2]):ids;
  const rack=d('div');rack.style.cssText='display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,13rem),1fr));gap:.5rem';
  const controls=[];const use=btn('Wstaw wybraną próbę',()=>enter(armed));use.disabled=true;
  for(const [id,title,cost,...expected] of probes){
   const card=d('article');card.style.cssText='border:1px solid currentColor;padding:.45rem;overflow-wrap:anywhere';
   const summary=d('p',ids.map((k,i)=>k+': '+expected[i]).join(' · '));
   const choose=btn('Wybierz '+id+' · '+cost+' ż.',()=>{
    armed=id;for(const [k,b] of controls)b.setAttribute('aria-pressed',String(k===id));use.disabled=false;
    const yes=candidates.filter(k=>expected[ids.indexOf(k)]==='TAK');const no=candidates.filter(k=>expected[ids.indexOf(k)]==='NIE');
    status.textContent='Plan: '+(spent+Number(cost))+'/3 ż. · przewidywane TAK: '+(yes.join(', ')||'—')+' · NIE: '+(no.join(', ')||'—');
   });
   choose.setAttribute('aria-pressed','false');choose.disabled=spent+Number(cost)>3||(first&&id===first[0]);
   controls.push([id,choose]);card.append(d('h4',id+' · '+title),summary,choose);rack.append(card);
  }
  status.textContent='Wykorzystano '+spent+'/3 ż. · Hipotezy: '+candidates.join(', ');
  panel.append(rack,status,use);
 }
 if(stage===3&&files['04-budzet-decyzja.txt']){
  const box=d('fieldset');box.append(d('legend','Rozpoznanie i decyzja'));
  for(const file of ['03-budzet-telemetria.txt','04-budzet-decyzja.txt'])if(files[file])box.append(d('p',files[file]));
  const select=(title,opts)=>{const l=d('label',title+' '),s=d('select');const start=d('option','Wybierz…');start.value='';s.append(start);for(const opt of opts){const o=d('option',opt);o.value=opt;s.append(o);}l.append(s);box.append(l);return s};
  const cause=select('Hipoteza',ids),action=select('Reakcja',['UZGODNIJ','ZAMROZ','WYCOFAJ','PRZEKAZ']);
  box.append(btn('Wstaw decyzję',()=>{if(cause.value&&action.value)enter(cause.value+'|'+action.value);else status.textContent='Wybierz hipotezę i reakcję.';}),status);panel.append(box);
 }
 return panel;
};

window.genesisBlindWorkbench=function(files,stage){
 const el=(tag,txt)=>{const a=document.createElement(tag);if(txt)a.textContent=txt;return a};
 const btn=(text,action)=>{const b=el('button',text);b.type='button';b.onclick=action;return b};
 const rows=path=>(files[path]||'').trim().split(/\r?\n/).slice(1).map(l=>l.split(';'));
 const panel=el('section');let target=null;
 panel.setAnswerTarget=input=>{target=input};const insert=value=>{if(target){target.value=value;target.focus()}};
 const status=el('p');status.setAttribute('role','status');
 const grid=()=>{const g=el('div');g.style.cssText='display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,14rem),1fr));gap:.5rem';return g};
 if(stage===1){
  const fields=grid(),chosen=new Set();
  panel.append(el('h3','Zablokuj politykę przed odsłonięciem'),el('p','Wybierz trzy warunki, które wolno stosować w ocenie próbek.'));
  for(const [code,description] of rows('01-plan-powtorki.csv')){
   const chip=btn(code+' · '+description,()=>{if(chosen.has(code))chosen.delete(code);else if(chosen.size<3)chosen.add(code);chip.setAttribute('aria-pressed',String(chosen.has(code)));status.textContent='Wybrane warunki: '+chosen.size+'/3.'});
   chip.setAttribute('aria-pressed','false');fields.append(chip);
  }
  panel.append(fields,btn('Zapisz konfigurację w odpowiedzi',()=>{if(chosen.size!==3){status.textContent='Wybierz dokładnie trzy warunki.';return;}insert([...chosen].sort().join('+'));}));
 }else if(stage===2){
  const blind=rows('02-slepa-proba.csv'),fields=grid(),choices=new Map();
  panel.append(el('h3','Ślepa powtórka'),el('p','Każdej próbce przypisz PASS, HOLD lub UNKNOWN. Brak danych nie jest tym samym co naruszenie.'));
  for(const [id,scope,chain,sources] of blind){const card=el('fieldset');card.append(el('legend',id+' · '+scope+' · '+chain+' · '+sources));
   for(const code of ['PASS','HOLD','UNKNOWN']){
    const opt=el('label'),r=el('input');r.type='radio';r.name='cr010-'+id;r.value=code;
    r.onchange=()=>{choices.set(id,code);status.textContent='Oceniono '+choices.size+'/'+blind.length+' próbek.'};opt.append(r,el('span',code));card.append(opt);
   }fields.append(card);
  }
  panel.append(fields,btn('Wstaw macierz decyzji',()=>{if(choices.size!==blind.length){status.textContent='Oceń każdą próbkę.';return;}insert([...choices].sort(([a],[b])=>a<b?-1:a>b?1:0).map(([id,result])=>id+'='+result).join(','));}));
 }else if(stage===3&&files['03-odsloniecie.txt']){
  const fields=grid(),label=el('label','Testowany warunek '),selection=el('select');const start=el('option','Wybierz…');start.value='';selection.append(start);
  for(const [id,desc] of rows('01-plan-powtorki.csv')){const o=el('option',id+' · '+desc);o.value=id;selection.append(o);}
  label.append(selection);
  panel.append(el('h3','Próba kontrolowana'),el('p',files['03-odsloniecie.txt']),label);
  for(const code of ['PASS','HOLD','UNKNOWN'])fields.append(btn(code,()=>{if(!selection.value){status.textContent='Wskaż testowany warunek.';return;}insert(code+'|'+selection.value);}));
  panel.append(fields);
 }
 panel.append(status);return panel;
};

window.genesisArchiveWorkbench=function(files,stage){
 const e=(tag,t)=>{const a=document.createElement(tag);if(t)a.textContent=t;return a;};
 const b=(t,f)=>{const a=e('button',t);a.type='button';a.onclick=f;return a;};
 const csv=p=>files[p]?.trim().split(/\r?\n/).slice(1).map(l=>l.split(';'))||[];
 const tiles=csv('02-certyfikat-puzzle.csv'), idx=csv('03-certyfikat-indeks.csv');
 const panel=e('section'); panel.append(e('h3','Pracownia rekonstrukcji certyfikatów'));
 let target=null;panel.setAnswerTarget=i=>{target=i};
 const send=v=>{if(target){target.value=v;target.focus();}};
 const label=r=>r[0]+' · '+r[1]+' | '+r[2]+' · '+r[3];
 const status=e('p');status.setAttribute('role','status');
 if(stage===1){
  const board=e('ol'),bank=e('div'),placed=[];
  board.setAttribute('aria-label','Złożony odpis');
  board.style.cssText='min-height:3rem;border:1px dashed currentColor;overflow-wrap:anywhere';
  bank.style.cssText='display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,13rem),1fr));gap:.4rem';
  const use=b('Wstaw kolejność do odpowiedzi',()=>send(placed.map(r=>r[0]).join('>')));
  function draw(){
   board.replaceChildren();bank.replaceChildren();let splits=0;
   placed.forEach((r,i)=>{
    const li=e('li',label(r)+' ');
    if((i===0&&r[1]!=='START')||(i>0&&placed[i-1][2]!==r[1])||(i===4&&r[2]!=='KONIEC'))splits++;
    const up=b('Przesuń '+r[0]+' wyżej',()=>{[placed[i-1],placed[i]]=[placed[i],placed[i-1]];draw()});up.disabled=i===0;
    li.append(up,b('Usuń '+r[0],()=>{placed.splice(i,1);draw();}));board.append(li);
   });
   tiles.filter(r=>!placed.includes(r)).forEach(r=>{
    const card=b(label(r),()=>put(r));card.draggable=true;
    card.ondragstart=ev=>ev.dataTransfer.setData('text/plain',r[0]);bank.append(card);
   });
   status.textContent='Płytki: '+placed.length+'/5 · Niezgodne szwy: '+splits;
   use.disabled=placed.length!==5;
  }
  function put(r){if(r&&placed.length<5&&!placed.includes(r)){placed.push(r);draw();}}
  board.ondragover=ev=>ev.preventDefault();
  board.ondrop=ev=>{ev.preventDefault();put(tiles.find(r=>r[0]===ev.dataTransfer.getData('text/plain')));};
  panel.append(e('p','Klikaj płytki lub przeciągaj je na listę. Kolejność możesz zmienić przyciskami.'),bank,board,status,b('Wyczyść planszę',()=>{placed.length=0;draw();}),use);draw();
 }else if(stage===2){
  const selectTile=e('select'),selectIndex=e('select');
  for(const [ctrl,title] of [[selectTile,'Płytka do uzupełnienia'],[selectIndex,'Rekord niezależnego indeksu']]){
   const opening=e('option','Wybierz…');opening.value='';ctrl.append(opening);
   const l=e('label',title+' ');l.append(ctrl);panel.append(l);
  }
  tiles.forEach((r,i)=>{const o=e('option',label(r));o.value=String(i);selectTile.append(o)});
  idx.forEach((r,i)=>{const o=e('option',label(r)+' · '+r[4]);o.value=String(i);selectIndex.append(o)});
  panel.append(status,b('Wstaw rekonstrukcję do odpowiedzi',()=>{
   if(selectTile.value===''||selectIndex.value===''){status.textContent='Wybierz płytkę i rekord indeksu.';return;}
   send(tiles[Number(selectTile.value)][0]+'|'+idx[Number(selectIndex.value)][3]);
  }));
 }else if(stage===3&&files['04-certyfikat-odbior.txt']){
  const v=e('input');v.type='text';v.autocomplete='off';v.maxLength=20;
  const l=e('label','Odzyskana wartość ');l.append(v);
  const decide=code=>{if(!v.value.trim()){status.textContent='Wpisz odzyskaną wartość.';return;}send(code+'|'+v.value.trim().toUpperCase());};
  panel.append(e('p',files['04-certyfikat-odbior.txt']),l,b('Archiwizuj',()=>decide('ARCHIWIZUJ')),b('Wstrzymaj',()=>decide('WSTRZYMAJ')),status);
 }
 return panel;
};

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
 if(files['02-cr017-bloki.csv']&&window.genesisCr017)return window.genesisCr017(files,stage??1);
 if(files['02-cr018-indeks.csv']&&window.genesisCr018)return window.genesisCr018(files,stage??1);
 if(files['02-cr015-swiadkowie.csv']&&window.genesisCr015)return window.genesisCr015(files,stage??1);
 if(files['02-cr016-inwentarz.csv']&&window.genesisCr016)return window.genesisCr016(files,stage??1);
 if(files['02-cr012-wersje.csv'])return window.genesisCr012(files,stage??1);
 if(files['02-triage.csv'])return window.genesisCr013(files,stage??1);
 if(files['02-odbior-repliki.csv'])return window.genesisCr014(files,stage??1);
 if(files['02-budzet-proby.csv'])return window.genesisBudgetWorkbench(files,stage??1);
 if(files['01-plan-powtorki.csv'])return window.genesisBlindWorkbench(files,stage??1);
 if(files['02-certyfikat-puzzle.csv'])return window.genesisArchiveWorkbench(files,stage??1);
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
