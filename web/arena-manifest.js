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
window.genesisManifestInspector=function(files){
 if(files['02-impulsy-kalibracji.csv'])return window.genesisClockWorkbench(files['02-impulsy-kalibracji.csv']);
 const panel=document.createElement('section'),button=document.createElement('button'),output=document.createElement('pre');
 button.type='button';button.textContent='Oblicz SHA-256 · payload.txt (UTF-8, z końcowym LF)';
 button.onclick=async()=>{try{const bytes=new TextEncoder().encode(files['payload.txt']);const hash=new Uint8Array(await crypto.subtle.digest('SHA-256',bytes));output.textContent=Array.from(hash,x=>x.toString(16).padStart(2,'0')).join('')}catch{output.textContent='Obliczenie skrótu nie powiodło się.'}};
 output.setAttribute('role','status');panel.append(button,output);return panel;
};
