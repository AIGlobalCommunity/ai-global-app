(()=>{'use strict';
const e=(tag,t)=>{const a=document.createElement(tag);if(t)a.textContent=t;return a;};
const b=(t,f)=>{const a=e('button',t);a.type='button';a.onclick=f;return a;};
const read=(files,key)=>(files[key]||'').trim().split(/\r?\n/).slice(1).map(s=>s.split(';'));
const grid=()=>{const a=e('div');a.style.cssText='display:grid;grid-template-columns:repeat(auto-fit,minmax(min(100%,13rem),1fr));gap:.6rem';return a;};
const card=()=>{const a=e('article');a.style.cssText='border:1px solid #608398;border-radius:.65rem;padding:.65rem;overflow-wrap:anywhere;min-width:0';return a;};
const live=()=>{const a=e('p');a.setAttribute('role','status');return a;};
function panel(title,brief){
 const a=card();a.append(e('h3',title),e('p',brief));let target=null;
 a.setAnswerTarget=i=>{target=i};a.write=v=>{if(target){target.value=v;target.focus();}};return a;
}
function toggle(label,change) {
 const a=b(label,()=>{const on=a.getAttribute('aria-pressed')!=='true';a.setAttribute('aria-pressed',String(on));a.style.outline=on?'2px solid #67e8f9':'';change(on);});
 a.setAttribute('aria-pressed','false');return a;
}
const bytes=hex=>hex.match(/.{2}/g)||[];
window.genesisCr017=(files,stage)=>{
 const mandate=files['01-cr017-mandat.txt'],p=panel('CR-017 · Stół odbudowy archiwum',mandate);
 const rows=read(files,'02-cr017-bloki.csv'),status=live(),tiles=grid();
 if(stage===1){
  const selected=new Set(),put=b('Wstaw parę bloków',()=>p.write([...selected].sort().join('+')));
  const draw=()=>{status.textContent='Na stole: '+[...selected].sort().join(', ')+(selected.size!==2?' · wybierz dokładnie dwa bloki':'');put.disabled=selected.size!==2;};
  for(const [id,role,rev,receipt,trace] of rows){
   const cell=card();cell.append(e('h4',id+' · '+role),e('p','Rewizja '+rev+' · '+receipt+' · archiwum '+trace),toggle('Dołóż '+id,on=>{if(on)selected.add(id);else selected.delete(id);draw();}));tiles.append(cell);
  }
  p.append(tiles,status,put);draw();return p;
 }
 if(stage===2){
  const trace=mandate.match(/Archiwum: ([A-F0-9]{8})\./)?.[1],rev=mandate.match(/rewizja (\d+)/)?.[1];
  const trusted=rows.filter(r=>r[2]===rev&&r[3]==='OK'&&r[4]===trace);
  const a=trusted.find(r=>r[1]==='D0'||r[1]==='D1'),q=trusted.find(r=>r[1]==='P');
  const data=new Map(read(files,'03-cr017-bajty.csv'));
  if(!a||!q||!data.has(a[0])||!data.has(q[0]))return p;
  const left=bytes(data.get(a[0])),right=bytes(data.get(q[0])),role=a[1]==='D0'?'D1':'D0';
  const output=Array(8).fill(''),put=b('Wstaw odtworzony blok',()=>p.write(role+'|'+output.join('')));
  const binary=h=>parseInt(h,16).toString(2).padStart(8,'0').replace(/(.{4})(.{4})/,'$1 $2');
  const refresh=()=>{
   const filled=output.filter(x=>/^[0-9A-F]{2}$/.test(x)).length;
   status.textContent=role+' · '+output.map(x=>/^[0-9A-F]{2}$/.test(x)?x:'??').join(' ')+' · wpisano: '+filled+'/8';put.disabled=filled!==8;
  };
  for(let i=0;i<8;i++){
   const cell=card(), label=e('label','Wynik HEX, bajt '+(i+1)+' '), input=e('input');
   input.type='text';input.maxLength=2;input.autocomplete='off';input.spellcheck=false;input.style.width='4rem';label.append(input);
   input.oninput=()=>{output[i]=input.value.trim().toUpperCase();refresh();};
   cell.append(e('h4','Bajt '+(i+1)),e('p',a[1]+' '+left[i]+' → '+binary(left[i])),e('p',' P '+right[i]+' → '+binary(right[i])),label);tiles.append(cell);
  }
  p.append(e('p','Dla każdej pozycji XOR daje 1 tylko przy różnych bitach. Wpisz po dwie cyfry HEX dla każdego bajtu.'),tiles,status,put);refresh();
 }else if(files['04-cr017-proba.csv']){
  const [first,...rest]=files['04-cr017-proba.csv'].trim().split(/\r?\n/),down=new Set(first.split(';')[1].split('+'));
  const route=new Set();
  const reply=action=>{
   if(route.size!==2){status.textContent='Wybierz dwie dostępne domeny użyte do odzyskania.';return;}
   p.write(action+'|'+[...route].sort().join('+'));
  };
  for(const line of rest.slice(1)){
   const [domain,role]=line.split(';'),cell=card();cell.append(e('h4',domain+' · '+role),e('p',down.has(domain)?'Domena niedostępna':'Domena dostępna'));
   if(!down.has(domain))cell.append(toggle('Użyj domeny '+domain,on=>{if(on)route.add(domain);else route.delete(domain);status.textContent='Domeny na trasie: '+([...route].sort().join(' + ')||'brak');}));
   tiles.append(cell);
  }
  p.append(e('p','Tablica dostępności po niezależnej próbie'),tiles,status,
   b('Bezpośredni odczyt',()=>reply('BEZPOSREDNIO')),b('Odtwórz z parzystości',()=>reply('ODTWORZ')),b('Wstrzymaj odzyskiwanie',()=>p.write('WSTRZYMAJ')));
 }
 return p;
};
async function hash(value){
 if(!globalThis.crypto?.subtle)throw new Error('Skorzystaj z bezpiecznego połączenia HTTPS.');
 const digest=await globalThis.crypto.subtle.digest('SHA-256',new TextEncoder().encode(value));
 return [...new Uint8Array(digest)].map(n=>n.toString(16).padStart(2,'0')).join('').toUpperCase();
}
window.genesisCr018=(files,stage)=>{
 const mandate=files['01-cr018-zlecenie.txt'],p=panel('CR-018 · Stół dowodów Merkle’a',mandate);
 const leaves=read(files,'02-cr018-indeks.csv'),tiles=grid();
 if(stage===1){
  for(const [id,pos,ref,rev,scope] of leaves){
   const a=card();a.append(e('h4',id+' · pozycja '+pos),e('p',ref+' · rewizja '+rev+' · '+scope),b('Wybierz '+id,()=>p.write(id)));tiles.append(a);
  }
  p.append(tiles);return p;
 }
 const ref=mandate.match(/identyfikator wpisu: ([A-F0-9]+)\./)?.[1], rev=mandate.match(/rewizji (\d+)/)?.[1];
 const leaf=leaves.find(r=>r[2]===ref&&r[3]===rev&&r[4]==='PROD');
 const siblings=read(files,'03-cr018-dowody.csv');
 if(!leaf||!siblings.length)return p;
 const chosen=new Map(),output=live(),submit=b('Wstaw ścieżkę dowodu',()=>p.write([0,1,2].map(n=>chosen.get(n)[0]).join('>')));
 let seq=0, pos=Number(leaf[1]);submit.disabled=true;
 const [seal,published]=read(files,'04-cr018-biuletyn.csv')[0]||[];
 async function draw(){
  const req=++seq;submit.disabled=chosen.size!==3;
  if(chosen.size!==3){output.textContent='Węzły na ścieżce: '+chosen.size+'/3.';return;}
  output.textContent='Obliczam skrót z wybranych węzłów…';
  let at=Number(leaf[1]);
  try{
   let digest=await hash('L:'+at+':'+leaf[0]+':'+leaf[2]+':'+leaf[3]+':'+leaf[4]);
   for(let n=0;n<3;n++){
    if(req!==seq)return;
    const candidate=chosen.get(n)[3];
    digest=await hash('N:'+(at%2?candidate+':'+digest:digest+':'+candidate));at=Math.floor(at/2);
   }
   if(req===seq)output.textContent='Wyliczony korzeń: '+digest;
  }catch(err){if(req===seq)output.textContent=err.message;}
 }
 for(let lev=0;lev<3;lev++){
  const a=card(),controls=[];a.append(e('h4','Warstwa '+lev),e('p','Bieżący indeks: '+pos));
  for(const option of siblings.filter(r=>Number(r[1])===lev)){
   const control=b('Wybierz '+option[0]+' · pozycja '+option[2],()=>{
    chosen.set(lev,option);for(const [id,c] of controls)c.setAttribute('aria-pressed',String(id===option[0]));draw();
   });
   control.setAttribute('aria-pressed','false');controls.push([option[0],control]);a.append(control,e('p',option[3]));
  }
  tiles.append(a);pos=Math.floor(pos/2);
 }
 p.append(e('p','Liść '+leaf[0]+' · pozycja '+leaf[1]+'. Wybierz po jednym sąsiednim węźle z każdej warstwy.'),tiles,output);
 if(stage===2)p.append(submit);
 else if(published)p.append(e('h4','Niezależny biuletyn'),e('p','Status podpisu: '+seal+' · opublikowany korzeń: '+published),
   b('Potwierdź obecność',()=>p.write('POTWIERDZ')),b('Odrzuć: inny korzeń',()=>p.write('ODRZUC_KORZEN')),b('Wstrzymaj: brak podpisu',()=>p.write('WSTRZYMAJ_PODPIS')));
 draw();return p;
};
})();
