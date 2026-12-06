(() => {
 'use strict';
 const spec={timewindow:82,seizureboard:83,fragmentboard:84,causaltrace:85,artifactprobe:86,kitbench:87};
 function parse(text){
   const lines=text.trim().split(/\r?\n/),cols=lines.shift().split(' | ');
   if(cols[0]!=='id'||cols.length<2)throw Error('Nieprawidłowy format tablicy');
   const rows=lines.filter(Boolean).map(line=>line.split(' | '));
   if(rows.some(row=>row.length!==cols.length))throw Error('Niekompletny rekord');
   return {cols,rows:rows.map(row=>Object.fromEntries(cols.map((col,i)=>[col,row[i]])))};
 }
 window.genesisEvidenceCommand=(cmd,mission,args,read,out)=>{
   if(spec[cmd]!==mission)throw Error('Polecenie dostępne w OP '+spec[cmd]);
   if(!args.length)throw Error('Składnia: '+cmd+' FILE [COLUMN VALUE]');
   const {cols,rows}=parse(read(args[0]));
   if(cmd==='causaltrace'&&args[1]==='PATH'){
     if(args.length!==4||!cols.includes('from_event'))throw Error('Składnia: causaltrace FILE PATH START END');
     const valid=rows.filter(r=>r.signed==='YES'&&r.relation==='OBSERVED');let path=[],node=args[2],seen=new Set();
     while(node!==args[3]){if(seen.has(node))throw Error('Cykl');seen.add(node);const next=valid.filter(r=>r.from_event===node);if(next.length!==1)throw Error('Brak jednoznacznego przejścia');path.push(next[0]);node=next[0].to_event;}
     if(!path.length)throw Error('Pusta ścieżka');out([...path.map(r=>r.id),+path.at(-1).time_s- +path[0].time_s].join('|'));return;
   }
   if(cmd==='artifactprobe'&&args[1]==='HEADER'){
     if(args.length!==3||!cols.includes('header_file'))throw Error('Składnia: artifactprobe FILE HEADER ID');
     const row=rows.find(r=>r.id===args[2]);if(!row||!/^[A-Za-z0-9-]+\.hex$/.test(row.header_file))throw Error('Nieznany nagłówek');
     const value=read('/evidence/'+row.header_file);if(!/^[a-f0-9]+$/i.test(value))throw Error('Nieprawidłowy HEX');out(row.id+' | '+value);return;
   }
   if(cmd==='kitbench'&&args[1]==='PLAN'){
     if(args.length!==2||!cols.includes('predecessor'))throw Error('Składnia: kitbench FILE PLAN');
     const tasks=Object.fromEntries(rows.filter(r=>r.authorised==='YES').map(r=>[r.task,r]));
     const memo=new Map(),active=new Set();
     function finish(key){if(memo.has(key))return memo.get(key);if(active.has(key)||!tasks[key])throw Error('Nieprawidłowa zależność');active.add(key);const r=tasks[key],duration=Number(r.duration);if(!Number.isFinite(duration)||duration<0)throw Error('Nieprawidłowy czas');const predecessors=r.predecessor==='NONE'?[]:r.predecessor.split('+').sort();let prior={time:0,path:[]};for(const k of predecessors){const v=finish(k);if(v.time>prior.time||!prior.path.length)prior=v;}const result={time:prior.time+duration,path:[...prior.path,r.id]};active.delete(key);memo.set(key,result);return result;}
     const result=finish('D');out([...result.path,result.time].join('|'));return;
   }
   if(args.length!==1&&args.length!==3)throw Error('Składnia: '+cmd+' FILE [COLUMN VALUE]');
   if(args.length===3&&!cols.includes(args[1]))throw Error('Nieznana kolumna');
   const chosen=rows.filter(r=>args.length===1||r[args[1]]===args[2]);
   if(!chosen.length)throw Error('Brak rekordów');
   const asInterval=r=>cols.includes('local_s')?[+r.local_s-+r.offset_s-+r.uncertainty_s,+r.local_s-+r.offset_s+ +r.uncertainty_s]:cols.includes('lower_utc')?[+r.lower_utc,+r.upper_utc]:cols.includes('offset')?[+r.offset,+r.offset+ +r.length]:null;
   const intervals=chosen.map(asInterval).filter(Boolean);
   const min=intervals.length?Math.min(...intervals.map(r=>r[0])):0,max=intervals.length?Math.max(...intervals.map(r=>r[1])):1;
   const evidenceRows=chosen.map(r=>({id:r.id,fields:cols.slice(1).map(k=>[k,r[k]]),interval:asInterval(r),warning:Object.values(r).some(v=>['NO','BLOCKED','WITHDRAWN','BROKEN','RW','UNAPPROVED'].includes(v))}));
   const kind=({82:'timeline',83:'seizure',84:'assembly',85:'causal',86:'artifact',87:'toolkit'})[mission];
   const label={timeline:'Przedziały i ślady czasowe',seizure:'Stanowisko zabezpieczenia',assembly:'Inspektor pozyskania',causal:'Graf przyczynowy i dowody',artifact:'Kompas artefaktów',toolkit:'Stanowisko zestawu śledczego'}[kind];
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
     const values=Object.fromEntries(r.fields);
     if(kind==='causal'&&values.from_event){const edge=el('div',null,'evidence-command-edge');edge.append(el('span',values.from_event),el('i','→'),el('span',values.to_event));cell.append(edge);}
     if(kind==='artifact'&&values.header_file)cell.append(el('div',values.header_file,'evidence-command-hex'));
     if(kind==='toolkit'&&values.task)cell.append(el('div',values.predecessor+' → '+values.task+' · '+values.duration+' min','evidence-command-plan'));
     const fields=el('div',null,'evidence-command-pills');for(const [key,value] of r.fields)fields.append(el('span',key+'='+value));cell.append(fields);grid.append(cell);
   }
   return grid;
 };
})();
