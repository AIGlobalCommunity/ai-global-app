(()=>{'use strict';
const e=(tag,t)=>{const a=document.createElement(tag);if(t)a.textContent=t;return a;};
const b=(t,f)=>{const a=e('button',t);a.type='button';a.onclick=f;return a;};
const grid=()=>{const a=e('div');a.style.cssText='display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,14rem),1fr));gap:.5rem';return a;};
const card=()=>{const a=e('article');a.style.cssText='border:1px solid currentColor;padding:.45rem;overflow-wrap:anywhere';return a;};
const live=()=>{const p=e('p');p.setAttribute('role','status');return p;};
const table=(files,path)=>(files[path]||'').trim().split(/\r?\n/).map(x=>x.split(';'));
const select=(label,values)=>{const l=e('label',label+' '),s=e('select');const nil=e('option','Wybierz…');nil.value='';s.append(nil);for(const [v,t] of values){const o=e('option',t);o.value=v;s.append(o);}l.append(s);return [l,s];};
function panel(title){
 const p=e('section');p.append(e('h3',title));let target=null;
 p.setAnswerTarget=i=>{target=i};p.answer=value=>{if(target){target.value=value;target.focus();}};return p;
}

window.genesisCr012=function(files,stage){
 const p=panel('Stół uzgodnień · dwa odpisy, jeden rekord'),status=live(),desk=grid();
 const versions=table(files,'02-cr012-wersje.csv').slice(1),slips=table(files,'03-cr012-zrodla.csv').slice(1);
 p.append(e('p',files['01-cr012-reguly.txt']));
 if(stage===1||stage===2){
  const choices=new Map();let total=0;
  for(const [id,title,a,c] of versions){
   const proof=slips.filter(x=>x[0]===id);if(stage===2&&!proof.length)continue;
   const cell=card(),preview=e('p','Uzgodniona wartość: —');total++;
   cell.append(e('h4',id+' · '+title),e('p','A: '+a),e('p','B: '+c));
   if(stage===1){
    const select=b('Oznacz rozbieżność '+id,()=>{if(choices.has(id))choices.delete(id);else choices.set(id,'TAK');select.setAttribute('aria-pressed',String(choices.has(id)));status.textContent='Oznaczone pola: '+choices.size+'.';});
    select.setAttribute('aria-pressed','false');cell.append(select);
   }else{
    const options=[];
    for(const [,copy,rev,scope,seal] of [...proof].sort((x,y)=>x[1].localeCompare(y[1],'en'))){
     const control=b('Użyj '+copy+' · '+id,()=>{choices.set(id,copy);for(const [name,node] of options)node.setAttribute('aria-pressed',String(name===copy));preview.textContent='Uzgodniona wartość: '+(copy==='A'?a:c);status.textContent='Uzgodnione pola: '+choices.size+'/'+total+'.';});
     control.setAttribute('aria-pressed','false');options.push([copy,control]);cell.append(e('p',copy+' · rewizja '+rev+' · '+scope+' · pieczęć '+seal),control);
    }cell.append(preview);
   }desk.append(cell);
  }
  p.append(desk,b(stage===1?'Wstaw rozbieżności':'Wstaw rekord uzgodnień',()=>{
   if(!choices.size||(stage===2&&choices.size!==total)){status.textContent='Zakończ wybór pól.';return;}
   const q=[...choices].sort(([x],[y])=>x.localeCompare(y,'en'));
   p.answer(stage===1?q.map(([id])=>id).join('+'):q.map(([id,src])=>id+'='+src).join(','));
  }),status);
 }else if(stage===3&&files['04-cr012-odbior.txt']){
  const l=e('label','Odcisk z odbioru '),input=e('input');input.type='text';input.autocomplete='off';input.maxLength=20;l.append(input);
  p.append(e('p',files['04-cr012-odbior.txt']),l,b('Scal rekord',()=>{if(!input.value.trim()){status.textContent='Wpisz zgodny odcisk.';return;}p.answer('SCAL|'+input.value.trim().toUpperCase());}),b('Kwarantanna: odcisk',()=>p.answer('KWARANTANNA|ODCISK')),b('Kwarantanna: świadek',()=>p.answer('KWARANTANNA|SWIADEK')),status);
 }
 return p;
};

window.genesisCr013=function(files,stage){
 const p=panel('Dyspozytornia alertów certyfikatów'),status=live();
 const owners=table(files,'03-triage-wlasciciele.csv').slice(1);
 if(stage===1){
  const alerts=table(files,'02-triage.csv').slice(1), cats=['WYCISZ','OBSERWUJ','ESKALUJ'], slots=new Map(), answers=new Map();
  const lanes=grid();for(const category of ['NOWE',...cats]){const lane=card(),body=e('div');lane.append(e('h4',category),body);lanes.append(lane);slots.set(category,body);}
  const use=b('Wstaw klasyfikację',()=>p.answer([...answers].sort(([a],[b])=>a.localeCompare(b,'en')).map(([id,a])=>id+'='+a).join(',')));use.disabled=true;
  for(const [id,scope,type,collector,minute] of alerts){
   const box=e('article'),[label,choice]=select('Decyzja '+id,cats.map(x=>[x,x]));
   choice.onchange=()=>{if(choice.value)answers.set(id,choice.value);else answers.delete(id);slots.get(choice.value||'NOWE').append(box);status.textContent='Rozpatrzono '+answers.size+'/'+alerts.length+' alertów.';use.disabled=answers.size!==alerts.length;choice.focus();};
   box.append(e('p',id+' · '+scope+' · '+type+' · '+collector+' · minuta '+minute),label);slots.get('NOWE').append(box);
  }
  p.append(e('p','Przesuń każdą kartę do kolejki odpowiadającej decyzji.'),lanes,status,use);
 }else if(stage===2){
  let order=[];const controls=grid(),buttons=new Map();const send=b('Wstaw kolejkę',()=>p.answer(order.join('>')));
  const draw=()=>{status.textContent='Kolejka przekazania: '+(order.join(' → ')||'pusta');send.disabled=order.length!==owners.length;for(const [id,control] of buttons)control.disabled=order.includes(id);};
  for(const [id,owner,weight,deadline] of owners){const a=card(),add=b('Dodaj '+id,()=>{order.push(id);draw()});buttons.set(id,add);a.append(e('p',id+' · '+owner+' · waga '+weight+' · SLA w minucie '+deadline),add);controls.append(a);}
  p.append(e('h4','Zbuduj kolejkę SLA'),controls,status,b('Cofnij ostatni wybór',()=>{order.pop();draw()}),send);draw();
 }else if(stage===3&&files['04-triage-decyzja.txt']){
  const choices=grid();for(const [id,owner] of owners)choices.append(b('Przekaż '+id+' · '+owner,()=>p.answer('PRZEKAZ|'+id)));
  p.append(e('h4','Przekazanie po niezależnej kontroli'),e('p',files['04-triage-decyzja.txt']),choices);
 }
 return p;
};

window.genesisCr014=function(files,stage){
 const p=panel('Pulpit próbnego przełączenia'),status=live(),cells=grid();
 const replicas=table(files,'02-odbior-repliki.csv').slice(1);
 if(stage===1){
  for(const [id,domain,scope,reads,log] of replicas){const a=card();a.append(e('h4',id),e('p',domain+' · '+scope+' · odczyt '+reads+' · dziennik '+log),b('Wybierz '+id,()=>p.answer(id)));cells.append(a);}
  p.append(e('p','Tor obecny: WSCHOD. Wskaż niezależną replikę spełniającą wszystkie wymogi.'),cells);
 }else if(stage===2){
  const [capLine,,...cohorts]=table(files,'03-odbior-ruch.csv');if(!capLine?.[1])return p;
  const capacity=Number(capLine[1]);const [l,choice]=select('Replika',replicas.map(([id])=>[id,id]));
  const slider=e('input');slider.type='range';slider.min='0';slider.max='100';slider.step='1';slider.value='0';
  const label=e('label','Procent ruchu ');label.append(slider);
  const values=[];
  for(const [name,n,min] of cohorts){const a=card(),readout=e('p'),meter=e('progress');meter.max=Number(n);meter.value=0;meter.setAttribute('aria-label','Odczyty: '+name);
   a.append(e('h4',name),e('p','Wszystkie odczyty: '+n+' · minimum: '+min),meter,readout);cells.append(a);values.push([Number(n),Number(min),readout,meter]);}
  function update(){const pct=Number(slider.value);let total=0;for(const [n,min,r,m] of values){const count=Math.floor(n*pct/100);total+=count;m.value=count;r.textContent=count+'/'+min+' odczytów'+(count<min?' · za mało':' · minimum spełnione');}
   status.textContent=pct+'% ruchu · razem '+total+'/'+capacity+' odczytów'+(total>capacity?' · przekroczona pojemność':'');}
  slider.oninput=update;update();
  p.append(l,label,cells,status,b('Wstaw konfigurację do odpowiedzi',()=>{if(!choice.value){status.textContent='Wybierz replikę.';return;}p.answer(choice.value+'|'+slider.value);}));
 }else if(stage===3&&files['04-odbior-proba.txt']){
  const msg=files['04-odbior-proba.txt'],id=msg.match(/na (R\d+):/)?.[1];p.append(e('p',msg));
  if(id)p.append(b('Utrzymaj pilotaż',()=>p.answer('UTRZYMAJ|'+id)));
  p.append(b('Cofnij: dziennik',()=>p.answer('COFNIJ|DZIENNIK')),b('Cofnij: kolejka',()=>p.answer('COFNIJ|KOLEJKA')));
 }
 return p;
};
})();
