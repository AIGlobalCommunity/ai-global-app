/* Scenario instruments operate on the files visible to this learner and stage. */
(() => {
  const csv = (read,path,header) => {
    const [columns,...lines] = read(path).trim().split(/\r?\n/);
    if (columns!==header) throw Error('Nieprawidłowy plik. Wymagane kolumny: '+header);
    return lines.map(line=>line.split(','));
  };
  const percentage = (n,d) => Math.round(1000*n/d)/10;
  function evidence(read,args) {
    const [file,audience,hour]=args;
    if (args.length!==3 || !['PARTNER','STAFF'].includes(audience) || !/^([01]?\d|2[0-3])$/.test(hour))
      throw Error('Składnia: bulletin PLIK PARTNER|STAFF GODZINA');
    const rows=csv(read,file,'id,claim,audience,status,expires').map(([id,claim,scope,status,expiry])=>{
      const reasons=[];
      if (scope!==audience) reasons.push('inny odbiorca');
      if (status!=='VERIFIED') reasons.push('brak weryfikacji');
      if (+expiry<+hour) reasons.push('wygasł');
      return {id:claim+' · '+id,text:reasons.join(', ')||'spełnia kryteria',pass:!reasons.length};
    });
    return ['Tablica redakcyjna',rows];
  }
  function bench(read,args) {
    if(args.length!==2) throw Error('Składnia: benchgap WYNIKI LIMITY');
    const limits=new Map(csv(read,args[1],'test,maximum_ms'));
    const rows=csv(read,args[0],'build,test,observed,receipt').map(([build,test,obs,receipt])=>{
      if(!limits.has(test)) throw Error('Brak limitu dla '+test);
      const gap=Number(limits.get(test))-Number(obs);
      return {id:build+' · '+test,text:'Zapas '+gap+' ms · '+receipt,pass:gap>=0&&receipt==='SIGNED'};
    });
    return ['Stanowisko odbioru · margines względem umowy',rows];
  }
  function mix(read,args) {
    if(args.length!==2||!/^\d{1,3}$/.test(args[1])||Number(args[1])>100)
      throw Error('Składnia: cohortmix PLIK WAGA_FAST_0–100');
    const data=csv(read,args[0],'unit,period,eligible,on_time'),weight=Number(args[1]);
    const rows=['BASE','NOW'].map(period=>{
      const group=data.filter(r=>r[1]===period);
      const byUnit=unit=>group.find(r=>r[0]===unit);
      const fast=byUnit('FAST'),slow=byUnit('SLOW');
      if(!fast||!slow) throw Error('Niepełny okres '+period);
      const crude=percentage(+fast[3]+Number(slow[3]),+fast[2]+Number(slow[2]));
      const standard=Math.round(10*(weight*fast[3]/fast[2]+(100-weight)*slow[3]/slow[2]))/10;
      return {id:period,text:'Surowy '+crude+'% · ważony '+standard+'%',values:[crude,standard]};
    });
    return ['Porównanie kohort · FAST '+weight+'% / SLOW '+(100-weight)+'%',rows];
  }
  const commands={bulletin:[62,evidence],benchgap:[63,bench],cohortmix:[64,mix]};
  window.genesisAssuranceCommand=(cmd,mission,args,read,out)=>{
    const [required,run]=commands[cmd];
    if(mission!==required) throw Error('Polecenie dostępne w OP'+required);
    const [label,rows]=run(read,args);
    out(label+'\n'+rows.map(r=>r.id+' | '+r.text).join('\n'));
    const metrics=mission===64?rows.map(r=>[r.id+' po standaryzacji (%)',r.values[1]])
      :[['Spełnia kryteria',rows.filter(r=>r.pass).length],['Do wyjaśnienia',rows.filter(r=>!r.pass).length]];
    document.dispatchEvent(new CustomEvent('genesis:console-lab',{detail:{mission,label,metrics,assuranceRows:rows}}));
  };
  window.genesisAssuranceBoard=(rows)=>{
    const grid=document.createElement('div');
    grid.className='intel-evidence-grid';
    for(const row of rows){
      const cell=document.createElement('article');
      cell.className='intel-evidence';
      if(row.pass!==undefined)cell.style.borderInlineStartColor=row.pass?'#65e7b6':'#ff9b94';
      const title=document.createElement('strong'),info=document.createElement('span');
      title.textContent=row.id;info.textContent=row.text;
      cell.append(title,info);
      if(row.values)for(const [i,value] of row.values.entries()){
        const meter=document.createElement('meter');
        meter.min=0;meter.max=100;meter.value=value;
        meter.setAttribute('aria-label',(i?'Ważony':'Surowy')+' wynik '+row.id);
        cell.append(meter);
      }
      grid.append(cell);
    }
    return grid;
  };
})();
