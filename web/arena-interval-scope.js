(()=>{'use strict';
const e=(tag,t)=>{const a=document.createElement(tag);if(t)a.textContent=t;return a;};
const b=(t,f)=>{const a=e('button',t);a.type='button';a.onclick=f;return a;};
const read=(files,key)=>(files[key]||'').trim().split(/\r?\n/).slice(1).map(s=>s.split(';'));
const grid=()=>{const a=e('div');a.style.cssText='display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,13rem),1fr));gap:.55rem';return a;};
const card=()=>{const a=e('article');a.style.cssText='border:1px solid #608398;border-radius:.65rem;padding:.65rem;overflow-wrap:anywhere;min-width:0';return a;};
const live=()=>{const a=e('p');a.setAttribute('role','status');return a;};
function panel(title,brief){
 const a=card();a.dataset.cryptoDesk='';a.append(e('h3',title),e('p',brief));let target=null;
 a.setAnswerTarget=i=>{target=i};a.write=v=>{if(target){target.value=v;target.focus();}};return a;
}
function toggle(label,change) {
 const a=b(label,()=>{const on=a.getAttribute('aria-pressed')!=='true';a.setAttribute('aria-pressed',String(on));a.style.outline=on?'2px solid #67e8f9':'';change(on);});
 a.setAttribute('aria-pressed','false');return a;
}
function choose(panel,rows,label,describe,send){
 const g=grid(),chosen=new Set(),msg=live(),put=b(send,()=>panel.write([...chosen].sort().join('+')));
 const refresh=()=>{msg.textContent='Wybrane: '+([...chosen].sort().join(', ')||'brak');put.disabled=chosen.size===0;};
 for(const row of rows){const id=row[0],a=card();a.append(e('h4',id),e('p',describe(row)),toggle(label+' '+id,on=>{if(on)chosen.add(id);else chosen.delete(id);refresh();}));g.append(a);}
 panel.append(g,msg,put);refresh();
}
function number(label){
 const l=e('label',label+' '), n=e('input');n.type='number';n.step='1';n.style.maxWidth='8rem';l.append(n);return [l,n];
}
function chart(rows,cutoff){
 const box=e('div'),NS='http://www.w3.org/2000/svg',svg=document.createElementNS(NS,'svg');
 const extent=rows.flatMap(r=>r.slice(1));if(Number.isFinite(cutoff))extent.push(cutoff);
 const lo=Math.min(...extent)-2,hi=Math.max(...extent)+2;
 const x=value=>58+Math.round((value-lo)*372/(hi-lo));
 svg.setAttribute('viewBox','0 0 450 130');svg.style.cssText='width:100%;max-width:49rem;display:block';svg.setAttribute('aria-hidden','true');
 function add(tag,attrs,value){const a=document.createElementNS(NS,tag);for(const [k,v] of Object.entries(attrs))a.setAttribute(k,String(v));if(value!==undefined)a.textContent=String(value);svg.append(a);}
 add('line',{x1:58,x2:430,y1:102,y2:102,stroke:'#a4bed1'});
 for(const v of [...new Set([lo,Math.floor((lo+hi)/2),hi])]){add('line',{x1:x(v),x2:x(v),y1:99,y2:106,stroke:'#a4bed1'});add('text',{x:x(v),y:122,'text-anchor':'middle',fill:'#e8f4ff','font-size':12},v);}
 rows.forEach(([id,a,z],i)=>{
  const y=25+28*i,color=['#67e8f9','#fcd34d','#c4b5fd'][i%3];
  add('text',{x:5,y:y+4,fill:color,'font-size':13},id);
  add('line',{x1:x(a),x2:x(z),y1:y,y2:y,stroke:color,'stroke-width':6,'stroke-linecap':'round'});
 });
 if(Number.isFinite(cutoff))add('line',{x1:x(cutoff),x2:x(cutoff),y1:7,y2:101,stroke:'#fb7185','stroke-dasharray':'4 3','stroke-width':2});
 box.append(svg,e('p',rows.map(([id,a,z])=>id+': ['+a+', '+z+'] s').join(' · ')+(Number.isFinite(cutoff)?' · Termin: '+cutoff+' s':'')));
 return box;
}
window.genesisCr015=(files,stage)=>{
 const p=panel('CR-015 · Laboratorium przedziałów czasu',files['01-cr015-mandat.txt']);
 const rows=read(files,'02-cr015-swiadkowie.csv');
 if(stage===1){
  choose(p,rows,'Dodaj świadka',([,d,rev,proof,trace,a,z])=>d+' · rewizja '+rev+' · podpis '+proof+' · zdarzenie '+trace+' · lokalnie ['+a+', '+z+']','Wstaw zestaw świadków');
  return p;
 }
 const selected=rows.filter(([,d,rev,proof,trace])=>d&&rev==='7'&&proof==='OK'&&files['01-cr015-mandat.txt'].includes(': '+trace+'.'));
 const offsets=new Map(read(files,'03-cr015-kalibracja.csv').map(([d,n])=>[d,Number(n)]));
 if(!selected.length||offsets.size!==3)return p;
 const draw=e('div');const bounds=selected.map(([id,d,,,,lo,hi])=>[id,Number(lo)-offsets.get(d),Number(hi)-offsets.get(d)]);
 const cutoff=Number(files['04-cr015-termin.txt']?.match(/: (\d+) s\./)?.[1]);
 if(stage===2){
  const switches=grid(),on=new Set();p.append(e('p','Włącz korektę dla każdego świadka. Odczytaj wspólną część trzech pasm, nie ich sumę.'),switches,draw);
  const update=()=>draw.replaceChildren(chart(selected.map(([id,,,,,a,z],i)=>on.has(id)?bounds[i]:[id,Number(a),Number(z)])),e('p','Skorygowano '+on.size+'/3 pasm.'));
  for(const [id,d,,,,a,z] of selected){const k=card();k.append(e('p',id+' · domena '+d+' · lokalnie ['+a+', '+z+']'),toggle('Skoryguj '+id+' (przesunięcie '+offsets.get(d)+' s)',active=>{if(active)on.add(id);else on.delete(id);update();}));switches.append(k);}
  const [a,start]=number('Początek'),[z,end]=number('Koniec'),msg=live();update();
  p.append(a,z,b('Wstaw przedział',()=>{if(!start.value||!end.value||!Number.isInteger(start.valueAsNumber)||!Number.isInteger(end.valueAsNumber)||start.valueAsNumber>end.valueAsNumber){msg.textContent='Wpisz dwie całkowite granice od niższej do wyższej.';return;}p.write(start.valueAsNumber+'|'+end.valueAsNumber);}),msg);
 }else{
  p.append(e('p',files['04-cr015-termin.txt']),chart(bounds,cutoff),
   b('Na czas',()=>p.write('DO_CZASU')),b('Po terminie',()=>p.write('PO_TERMINIE')),b('Nie można rozstrzygnąć',()=>p.write('NIEROZSTRZYGNIETE')));
 }
 return p;
};
window.genesisCr016=(files,stage)=>{
 const p=panel('CR-016 · Symulator zakresu unieważnienia',files['01-cr016-mandat.txt']);
 const inventory=read(files,'02-cr016-inwentarz.csv');
 if(stage===1){choose(p,inventory,'Zaznacz usługę',([,scope,cert,hash])=>scope+' · '+cert+' · odcisk '+hash,'Wstaw zakres');return p;}
 const required=inventory.filter(([,scope,cert,hash])=>scope==='PROD'&&cert==='OK'&&files['01-cr016-mandat.txt'].includes(': '+hash+'.')).map(([id])=>id);
 const ops=read(files,'03-cr016-operacje.csv').map(([id,cost,scope])=>[id,Number(cost),scope.split('+')]);
 const [limit,blocked]=read(files,'04-cr016-kontrola.csv')[0]||['15','BRAK'];
 const choices=grid(),selected=new Set(),meter=live(),coverage=live(),use=b('Wstaw pakiet',()=>p.write([...selected].sort().join('+')));
 p.append(e('p','Zakres do objęcia: '+required.join(', ')),e('p','Limit kosztu: '+limit+' · wyłączona operacja: '+blocked),choices,meter,coverage,use);
 function draw(){
  const affected=new Set(),cost=ops.reduce((sum,[id,n,scope])=>{
   if(!selected.has(id))return sum;
   for(const s of scope)affected.add(s);return sum+n;
  },0);
  const missing=required.filter(id=>!affected.has(id)),outside=[...affected].filter(id=>!required.includes(id)).sort();
  meter.textContent='Koszt '+cost+'/'+limit+(cost>Number(limit)?' · przekroczony limit':'')+' · operacje: '+selected.size;
  coverage.textContent='Brakujące: '+(missing.join(', ')||'brak')+' · poza zakresem: '+(outside.join(', ')||'brak');
  use.disabled=selected.size===0;
 }
 for(const [id,cost,scope] of ops){const a=card(),control=toggle('Dodaj '+id,on=>{if(on)selected.add(id);else selected.delete(id);draw();});
  a.append(e('h4',id),e('p','Koszt '+cost+' · usługi: '+scope.join(', ')),control);
  if(id===blocked){control.disabled=true;a.append(e('p','Operacja wyłączona przez kontrolę.'));}choices.append(a);
 }
 if(stage===3)p.append(b('Wstrzymaj: brak zgodnego pakietu',()=>p.write('WSTRZYMAJ')));
 draw();return p;
};
})();
