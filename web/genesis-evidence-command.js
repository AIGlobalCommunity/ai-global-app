(() => {
 'use strict';
 const spec={timewindow:82,seizureboard:83,fragmentboard:84};
 function parse(text){
   const lines=text.trim().split(/\r?\n/),cols=lines.shift().split(' | ');
   if(cols[0]!=='id'||cols.length<2)throw Error('Nieprawidłowy format tablicy');
   const rows=lines.filter(Boolean).map(line=>line.split(' | '));
   if(rows.some(row=>row.length!==cols.length))throw Error('Niekompletny rekord');
   return {cols,rows:rows.map(row=>Object.fromEntries(cols.map((col,i)=>[col,row[i]])))};
 }
 window.genesisEvidenceCommand=(cmd,mission,args,read,out)=>{
   if(spec[cmd]!==mission)throw Error('Polecenie dostępne w OP '+spec[cmd]);
   if(args.length!==1&&args.length!==3)throw Error('Składnia: '+cmd+' FILE [COLUMN VALUE]');
   const {cols,rows}=parse(read(args[0]));
   if(args.length===3&&!cols.includes(args[1]))throw Error('Nieznana kolumna');
   const chosen=rows.filter(r=>args.length===1||r[args[1]]===args[2]);
   if(!chosen.length)throw Error('Brak rekordów');
   const asInterval=r=>cols.includes('local_s')?[+r.local_s-+r.offset_s-+r.uncertainty_s,+r.local_s-+r.offset_s+ +r.uncertainty_s]:cols.includes('lower_utc')?[+r.lower_utc,+r.upper_utc]:cols.includes('offset')?[+r.offset,+r.offset+ +r.length]:null;
   const intervals=chosen.map(asInterval).filter(Boolean);
   const min=intervals.length?Math.min(...intervals.map(r=>r[0])):0,max=intervals.length?Math.max(...intervals.map(r=>r[1])):1;
   const evidenceRows=chosen.map(r=>({id:r.id,fields:cols.slice(1).map(k=>[k,r[k]]),interval:asInterval(r),warning:Object.values(r).some(v=>['NO','BLOCKED','WITHDRAWN','BROKEN','RW','UNAPPROVED'].includes(v))}));
   const kind=mission===82?'timeline':mission===83?'seizure':'assembly';
   const label={timeline:'Przedziały i ślady czasowe',seizure:'Stanowisko zabezpieczenia',assembly:'Inspektor pozyskania'}[kind];
   out([cols.join(' | '),...chosen.map(r=>cols.map(k=>r[k]).join(' | ')),...evidenceRows.filter(r=>r.interval).map(r=>r.id+' | ['+r.interval.join(', ')+']')].join('\n'));
   document.dispatchEvent(new CustomEvent('genesis:console-lab',{detail:{mission,label,kind,min,max,evidenceRows,metrics:[['Rekordy widoczne',chosen.length],['Wszystkie rekordy',rows.length]]}}));
 };
 window.genesisEvidenceBoard=({kind,min,max,evidenceRows})=>{
   const el=(tag,text,cls)=>{const e=document.createElement(tag);if(text!=null)e.textContent=text;if(cls)e.className=cls;return e};
   const grid=el('div',null,'evidence-command-grid evidence-command-'+kind);
   for(const r of evidenceRows){
     const cell=el('article',null,'evidence-command-row');cell.dataset.warning=String(r.warning);
     cell.append(el('strong',r.id));
     if(r.interval){const track=el('div',null,'evidence-command-track');const bar=el('i');bar.style.left=(100*(r.interval[0]-min)/Math.max(1,max-min))+'%';bar.style.width=(100*(r.interval[1]-r.interval[0])/Math.max(1,max-min))+'%';track.append(bar);cell.append(track,el('small','Przedział: ['+r.interval.join(', ')+']'));}
     const fields=el('div',null,'evidence-command-pills');for(const [key,value] of r.fields)fields.append(el('span',key+'='+value));cell.append(fields);grid.append(cell);
   }
   return grid;
 };
})();
