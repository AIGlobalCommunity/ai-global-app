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
window.genesisManifestInspector=function(files,stage){
 if(files['02-karty-pakietu.csv'])return window.genesisEvidencePack(files,stage??1);
 if(files['02-impulsy-kalibracji.csv'])return window.genesisClockWorkbench(files['02-impulsy-kalibracji.csv']);
 const panel=document.createElement('section'),button=document.createElement('button'),output=document.createElement('pre');
 button.type='button';button.textContent='Oblicz SHA-256 · payload.txt (UTF-8, z końcowym LF)';
 button.onclick=async()=>{try{const bytes=new TextEncoder().encode(files['payload.txt']);const hash=new Uint8Array(await crypto.subtle.digest('SHA-256',bytes));output.textContent=Array.from(hash,x=>x.toString(16).padStart(2,'0')).join('')}catch{output.textContent='Obliczenie skrótu nie powiodło się.'}};
 output.setAttribute('role','status');panel.append(button,output);return panel;
};
