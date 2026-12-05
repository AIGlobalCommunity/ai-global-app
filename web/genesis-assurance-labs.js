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

  function tender(read,args){
    if(args.length!==2||!Number.isFinite(+args[1]))throw Error('Składnia: tendercheck FILE LIMIT_H');
    const limit=+args[1],rows=csv(read,args[0],'offer,provenance,update_hours,continuity_hours,price,maintenance').map(([id,origin,update,continuity,price,maintenance])=>{
      const reasons=[];if(origin!=='VERIFIED')reasons.push('pochodzenie');if(+update>limit)reasons.push('aktualizacja');if(+continuity>4)reasons.push('ciągłość');
      return {id,text:'TCO '+(+price+3*+maintenance)+' · '+(reasons.join(', ')||'spełnia bramki'),pass:!reasons.length};
    });return ['Macierz ofert · bramki i TCO',rows];
  }
  function cover(read,args){
    const [file,...ids]=args;if(!ids.length||new Set(ids).size!==ids.length)throw Error('Składnia: covercheck FILE ID ID ...');
    const data=csv(read,file,'control,covers,cost,verified'),selected=ids.map(id=>data.find(r=>r[0]===id));
    if(selected.some(r=>!r))throw Error('Nieznane ID kontroli');
    const verified=selected.filter(r=>r[3]==='YES'),covered=new Set(verified.flatMap(r=>r[1].split('+')));
    return ['Portfel kontroli · koszt '+selected.reduce((s,r)=>s+ +r[2],0),['ORIGIN','UPDATE','RECOVERY'].map(id=>({id,text:verified.filter(r=>r[1].split('+').includes(id)).map(r=>r[0]).join(', ')||'brak pokrycia',pass:covered.has(id)})).concat(selected.map(r=>({id:r[0],text:'Koszt '+r[2]+' · '+r[3],pass:r[3]==='YES'})))];
  }
  function bia(read,args){
    if(args.length!==1)throw Error('Składnia: biacalc FILE');
    return ['Business impact analysis',csv(read,args[0],'service,loss_per_hour,max_loss,rpo_minutes,required').map(([id,loss,max,rpo,required])=>({id,text:'Graniczny czas '+(60*Number(max)/Number(loss))+' min · RPO '+rpo+' min · required='+required,pass:required==='YES'}))];
  }
  function critical(read,args){
    if(args.length!==1)throw Error('Składnia: criticalpath FILE');
    const jobs=csv(read,args[0],'job,after,minutes'),byId=new Map(jobs.map(([id,after,minutes])=>[id,{after:after==='START'?[]:after.split('+'),minutes:+minutes}]));
    const memo=new Map(),visiting=new Set();
    function finish(id){
      if(memo.has(id))return memo.get(id);if(visiting.has(id)||!byId.has(id))throw Error('Nieprawidłowa zależność: '+id);visiting.add(id);
      const job=byId.get(id);if(!Number.isFinite(job.minutes)||job.minutes<0)throw Error('Nieprawidłowy czas');
      const prev=job.after.map(finish).sort((a,b)=>b.end-a.end||a.path.localeCompare(b.path))[0]||{end:0,path:''};
      const result={start:prev.end,end:prev.end+job.minutes,path:prev.path?prev.path+'>'+id:id};memo.set(id,result);visiting.delete(id);return result;
    }
    const result=jobs.map(r=>({id:r[0],...finish(r[0])})),last=[...result].sort((a,b)=>b.end-a.end||a.path.localeCompare(b.path))[0],critical=new Set(last.path.split('>'));
    const rows=result.map(r=>({id:r.id,text:'START '+r.start+' min · END '+r.end+' min'+(critical.has(r.id)?' · ścieżka krytyczna':''),start:r.start,end:r.end,pass:critical.has(r.id)}));
    return ['Harmonogram równoległy · '+last.end+' min · '+last.path,rows];
  }
  function recovery(read,args){
    const [file,id,rto,rpo]=args;if(args.length!==4||!Number.isFinite(+rto)||!Number.isFinite(+rpo))throw Error('Składnia: recoverycheck FILE ID RTO RPO');
    const rows=csv(read,file,'trial,service,restore_min,data_loss_min,signature').filter(r=>r[1]===id).map(([trial,svc,restore,loss,signature])=>({id:trial,text:'RTO '+restore+'/'+rto+' · RPO '+loss+'/'+rpo+' · '+signature,pass:+restore<=+rto&&+loss<=+rpo&&signature==='SIGNED'}));if(!rows.length)throw Error('Brak prób tej usługi');return ['Niezależna próba odtwarzania',rows];
  }
  function chronicle(read,args){
    if(args.length!==2)throw Error('Składnia: chronicle FILE CASE');
    const rows=csv(read,args[0],'event,case_id,phase,minute,confidence,source').filter(r=>r[1]===args[1]).sort((a,b)=>+a[3]-+b[3]).map(([id,cs,phase,minute,confidence,source])=>({id,text:minute+' min · '+phase+' · '+source+' · '+confidence,pass:confidence==='VERIFIED'}));return ['Oś czasu · '+args[1],rows];
  }
  function scope(read,args){
    if(args.length<2||args.length>3)throw Error('Składnia: scopecheck FILE CASE [CORRECTIONS]');
    const updates=new Map(args[2]?csv(read,args[2],'correction,asset,signature,confirmed').filter(r=>r[2]==='VALID').map(r=>[r[1],r[3]]):[]);
    const rows=csv(read,args[0],'asset,case_id,classification,observed,confirmed,source').filter(r=>r[1]===args[1]).map(([id,cs,classification,observed,confirmed,source])=>({id,text:classification+' · '+source+(updates.has(id)?' · korekta VALID':'')+' · confirmed='+(updates.get(id)||confirmed),critical:classification==='CRITICAL',pass:(updates.get(id)||confirmed)==='YES'}));
    return ['Zakres · potwierdzone '+rows.filter(r=>r.pass).length+' · krytyczne '+rows.filter(r=>r.pass&&r.critical).length,rows];
  }
  function waiver(read,args){
    if(args.length<2||args.length>3)throw Error('Składnia: waivercheck WNIOSKI DOWODY [ID]');
    const controls=csv(read,args[1],'application,control');
    const rows=csv(read,args[0],'application,practice_days,assessed,age_days,sponsor').map(([id,days,assessed,age,sponsor])=>{
      const evidence=new Set(controls.filter(r=>r[0]===id).map(r=>r[1]));
      const checks=[['praktyka',+days>=60],['ocena',assessed==='YES'],['aktualność',+age<=180],['sponsor',sponsor==='LEAD'],['dowody',['BASIC','REVIEW'].every(c=>evidence.has(c))]];
      return {id,text:checks.map(([name,ok])=>(ok?'✓ ':'✕ ')+name).join(' · '),pass:checks.every(([,ok])=>ok)};
    });
    const filtered=args[2]?rows.filter(r=>r.id===args[2]):rows;
    if(!filtered.length)throw Error('Nieznany wniosek');
    return ['Komisja · kryteria równoważności',filtered];
  }
  function leases(read,args){
    if(args.length!==3||!/^\d+$/.test(args[2]))throw Error('Składnia: leaseview PLIK ALIAS MINUTA_UTC');
    const rows=csv(read,args[0],'session,alias,start_utc,end_utc').filter(r=>r[1]===args[1]).map(([id,alias,start,end])=>{
      const pass=+start<=+args[2]&&+args[2]<+end;
      return {id,text:'['+start+', '+end+') UTC · '+(pass?'aktywna':'poza oknem'),start:+start,end:+end,pass};
    });
    if(!rows.length)throw Error('Alias nie występuje w rejestrze');
    return ['Dzierżawy aliasu · '+args[1],rows];
  }
  function pair(read,args){
    if(args.length!==3||args[1]===args[2])throw Error('Składnia: pairtest PLIK ID_1 ID_2 (dwa różne pytania)');
    const data=csv(read,args[0],'question,cost,hours,H0,H1,H2,H3');
    const selected=args.slice(1).map(id=>data.find(r=>r[0]===id));
    if(selected.some(r=>!r))throw Error('Nieznane ID pytania');
    const signatures=[0,1,2,3].map(h=>selected.map(r=>r[3+h]).join(''));
    const rows=signatures.map((bits,h)=>({id:'H'+h,text:bits+' · '+(signatures.indexOf(bits)===signatures.lastIndexOf(bits)?'unikalny':'wspólny wzorzec'),pass:signatures.indexOf(bits)===signatures.lastIndexOf(bits)}));
    return ['Tablica pytań · koszt '+selected.reduce((sum,r)=>sum+Number(r[1]),0)+' · czas '+Math.max(...selected.map(r=>+r[2]))+' h',rows];
  }
  function priorities(read,args){
    if(args.length!==3||!/^\d+$/.test(args[2]))throw Error('Składnia: prioritydesk KOLEJKA DECYZJE OPÓŹNIENIE_MIN');
    const owners=new Map(csv(read,args[1],'decision,owner,status').map(([key,owner,status])=>[key,{owner,status}]));
    const rows=csv(read,args[0],'request,decision,loss_if_wrong,loss_if_informed,delivery,decision_at').map(([id,key,wrong,informed,delivery,deadline])=>{
      const desk=owners.get(key);
      if(!desk)throw Error('Brak właściciela decyzji '+key);
      const slack=Number(deadline)-Number(delivery)-Number(args[2]);
      return {id,text:desk.owner+' · '+desk.status+' · wartość '+(wrong-informed)+' · zapas '+slack+' min',measurements:[['Strata bez informacji',+wrong],['Strata po decyzji',+informed]],pass:desk.status==='OPEN'&&slack>=0};
    });
    return ['Okno decyzji · opóźnienie '+args[2]+' min',rows];
  }
  function maintenance(read,args){
    if(args.length!==3)throw Error('Składnia: contextjoin ALARMY KALENDARZ SITE');
    const windows=csv(read,args[1],'window,site,start_min,end_min,expected,approved');
    const rows=csv(read,args[0],'event,site,minute,signal').filter(r=>r[1]===args[2]||args[2]==='ALL').map(([id,site,time,signal])=>{
      const match=windows.find(w=>w[1]===site&&+w[2]<=+time&&+time<+w[3]&&w[4]===signal&&w[5]==='YES');
      const siteWindows=windows.filter(w=>w[1]===site);
      return {id,timeline:{minute:+time,windows:siteWindows},text:site+' · '+time+' min · '+signal+' · '+(match?match[0]:'brak dopasowania'),pass:!!match};
    });
    if(!rows.length)throw Error('Nieznana lokalizacja');
    return ['Kalendarz prac · '+args[2],rows];
  }
  function postings(read,args){
    if(args.length!==3||!/^\d+$/.test(args[2]))throw Error('Składnia: ledgerstep DOSTAWY DZIENNIK LICZBA_WIERSZY');
    const entries=csv(read,args[0],'delivery,business_id,amount');
    const limit=Number(args[2]);if(limit<1||limit>entries.length)throw Error('Zakres od 1 do '+entries.length);
    const actual=new Map(csv(read,args[1],'delivery,posted'));
    const seen=new Set(),rows=[];
    for(const [id,business,amount] of entries.slice(0,limit)){
      const repeat=seen.has(business);seen.add(business);
      const expected=repeat?0:Math.floor((Number(amount)+1)/2);
      const booked=actual.get(id);
      rows.push({id,text:business+' · '+(repeat?'ponowienie':'pierwsza dostawa')+' · wymagane '+expected+' · zapisane '+booked,measurements:[['Kontrakt',expected],['Dziennik',Number(booked)]],pass:booked!==undefined&&expected===Number(booked)});
    }
    return ['Ślad wykonania · pierwsze '+limit+' dostaw',rows];
  }

  function patchrank(read,args){
    if(args.length<2||args.length>3)throw Error('Składnia: patchrank ASSETS FINDINGS [FINDING]');
    const assets=new Map(csv(read,args[0],'asset,version,exposure,critical').map(r=>[r[0],r]));
    const rows=csv(read,args[1],'finding,asset,version,severity,exploited,age_days').filter(r=>!args[2]||r[0]===args[2]).map(([id,asset,version,severity,exploited,age])=>{
      const a=assets.get(asset);if(!a)throw Error('Brak zasobu '+asset);
      const current=a[1]===version&&+age<=30,score=3*+severity+(a[2]==='PUBLIC'?4:0)+2*+a[3]+5*+exploited;
      return {id,text:asset+' · '+(current?'aktualny · priorytet '+score:'wykluczony · '+(a[1]!==version?'wersja':'wiek')),pass:current,measurements:[['Wynik priorytetu',current?score:0],['Severity',+severity]]};
    });
    if(!rows.length)throw Error('Brak wskazanego finding');
    return ['Tablica aktualności i priorytetu podatności',rows];
  }
  function patchplan(read,args){
    if(args.length!==3||!Number.isFinite(+args[2]))throw Error('Składnia: patchplan OPTIONS FINDING LIMIT_MIN');
    const data=csv(read,args[0],'action,finding,minutes,risk_reduction,approved'),rows=[];
    for(let i=0;i<data.length;i++)for(let j=i+1;j<data.length;j++){
      const a=data[i],b=data[j],minutes=+a[2]+ +b[2],gain=+a[3]+ +b[3],valid=a[4]==='YES'&&b[4]==='YES'&&((a[1]===args[1])!==(b[1]===args[1]))&&minutes<=+args[2];
      rows.push({id:a[0]+' | '+b[0],text:minutes+' min · redukcja '+gain+' · '+(valid?'wykonalna':'odrzucona'),pass:valid,measurements:[['Minuty',minutes],['Redukcja',gain]]});
    }
    return ['Porównanie par zmian',rows];
  }
  function controlaudit(read,args){
    if(args.length<2||args.length>3)throw Error('Składnia: controlaudit SCENARIOS OBSERVATIONS [SCENARIO]');
    const policy=new Map(csv(read,args[0],'scenario,control,expected,critical').map(r=>[r[0],r]));
    return ['Macierz niezależnej oceny',csv(read,args[1],'observation,scenario,actual,scope,signature').filter(r=>!args[2]||r[1]===args[2]).map(([obs,id,actual,scope,sig])=>{
      const p=policy.get(id);if(!p)throw Error('Nieznany scenariusz '+id);
      const valid=scope==='PROD'&&sig==='SIGNED';
      return {id,text:p[1]+' · '+p[2]+' → '+actual+' · '+(valid?(p[2]===actual?'zgodny':'niezgodny'):'wykluczony')+' · '+(p[3]==='1'?'krytyczny':'standard'),pass:valid&&p[2]===actual};
    })];
  }
  function auditvoices(read,args){
    if(args.length!==2)throw Error('Składnia: auditvoices SAMPLES SCENARIO');
    const groups=new Map();
    for(const [sample,scenario,assessor,scope,sig,actual] of csv(read,args[0],'sample,scenario,assessor,scope,signature,actual')){
      if(scenario!==args[1]||scope!=='PROD'||sig!=='SIGNED'||!assessor.startsWith('AUD-'))continue;
      if(!groups.has(assessor))groups.set(assessor,[]);
      groups.get(assessor).push([sample,actual]);
    }
    return ['Niezależni asesorzy',Array.from(groups,([id,records])=>({id,text:records.map(r=>r.join(':')).join(' · '),pass:records.every(r=>r[1]==='BLOCK')}))];
  }

  function forensicView(kind,read,args){
    if(args.length<2||args.length>3)throw Error('Składnia: polecenie FILE COLUMN [VALUE]');
    const [header,...lines]=read(args[0]).trim().split(/\r?\n/),cols=header.split(','),idx=cols.indexOf(args[1]);
    if(idx<0)throw Error('Nieznana kolumna: '+args[1]);
    const rows=lines.map(line=>line.split(',')).filter(r=>args.length===2||r[idx]===args[2]);
    if(!rows.length)throw Error('Brak dopasowania');
    const groups=new Map();
    for(const row of rows){const key=row[idx];groups.set(key,(groups.get(key)||0)+1);}
    const names={custody:'Łańcuch odpowiedzialności',mail:'Korelacja poczty',vault:'Magazyn dowodów'};
    return [names[kind]+' · '+args[1],rows.map(row=>{
      const v=Object.fromEntries(cols.map((key,i)=>[key,row[i]]));
      const labels=kind==='custody'?(v.from_holder?[v.previous_holder,v.from_holder,v.receipt]:v.authority?[v.authority,v.seal,v.condition]:v.role?[v.role,v.scope,v.approval]:[v.receipt,'SHA-256',v.bytes+' B'])
        :kind==='mail'?(v.header_id?[v.header_id,Math.abs(+v.header_min-+v.gateway_min)+' min',v.gateway_id]:v.mailbox?[v.mailbox,v.folder,'D'+v.day]:v.scope?[v.scope,'HEAD '+v.headers,'LOG '+v.log]:[v.receipt,'SHA-256',v.bytes+' B'])
        :(v.domain?[v.primary_domain,v.domain,v.access]:v.writeblock?['WB '+v.writeblock,v.source,v.target]:v.independent?['IND '+v.independent,'HASH '+v.hash_match,v.source]:[v.receipt,'SHA-256',v.bytes+' B']);
      return {id:row[0],text:cols.slice(1).map((col,i)=>col+'='+row[i+1]).join(' · '),forensic:{kind,labels:labels.map(String)},measurements:[['Liczba w grupie',groups.get(row[idx])],['Wartość ostatniego pola',Number(row.at(-1))||0]]};
    })];
  }
  const commands={custodyview:[76,(read,args)=>forensicView('custody',read,args)],mailview:[77,(read,args)=>forensicView('mail',read,args)],vaultview:[78,(read,args)=>forensicView('vault',read,args)],patchrank:[74,patchrank],patchplan:[74,patchplan],controlaudit:[75,controlaudit],auditvoices:[75,auditvoices],prioritydesk:[71,priorities],contextjoin:[72,maintenance],ledgerstep:[73,postings],waivercheck:[68,waiver],leaseview:[69,leases],pairtest:[70,pair],tendercheck:[65,tender],covercheck:[65,cover],biacalc:[66,bia],criticalpath:[66,critical],recoverycheck:[66,recovery],chronicle:[67,chronicle],scopecheck:[67,scope],bulletin:[62,evidence],benchgap:[63,bench],cohortmix:[64,mix]};
  window.genesisAssuranceCommand=(cmd,mission,args,read,out)=>{
    const [required,run]=commands[cmd];
    if(mission!==required) throw Error('Polecenie dostępne w OP'+required);
    const [label,rows]=run(read,args);
    out(label+'\n'+rows.map(r=>r.id+' | '+r.text).join('\n'));
    const metrics=mission>=76&&mission<=78?[['Rekordy w widoku',rows.length],['Suma ostatniego pola',rows.reduce((sum,r)=>sum+r.measurements[1][1],0)]]:mission===64?rows.map(r=>[r.id+' po standaryzacji (%)',r.values[1]])
      :[['Spełnia kryteria',rows.filter(r=>r.pass).length],['Do wyjaśnienia',rows.filter(r=>!r.pass).length]];
    document.dispatchEvent(new CustomEvent('genesis:console-lab',{detail:{mission,label,metrics,assuranceRows:rows}}));
  };
  // Populate the actual terminal with parameters from this learner's dataset.
  window.genesisRfiExperiment=(mission,files)=>{
    const panel=document.createElement('section');
    panel.className='rfi-experiment';
    const title=document.createElement('h4');
    const config={
      76:['Stanowisko dowodowe','intake.csv','authority','Zakres'],
      77:['Eksport poczty','mail-exports.csv','mailbox','Skrzynka'],
      78:['Stacja obrazowania','imaging.csv','writeblock','Blokada zapisu'],
      74:['Analiza priorytetów','findings.csv','finding','Zgłoszenie podatności'],
      75:['Macierz prób','scenarios.csv','scenario','Scenariusz kontroli'],
      71:['Symulator opóźnienia','queue.csv','request','Opóźnienie w minutach'],
      72:['Kalendarz terenowy','signals.csv','site','Lokalizacja'],
      73:['Odtwarzanie księgowań','deliveries.csv','delivery','Ile dostaw odtworzyć'],
      68:['Stół komisji','applications.csv','application','Wniosek'],
      69:['Oś dzierżawy','leases.csv','alias','Alias'],
      70:['Projekt zapytań','questions.csv','question','Pierwsze pytanie']
    }[mission];
    const [caption,source,column,firstLabel]=config;
    title.textContent=caption;
    panel.append(title);
    const lines=files['/evidence/'+source]?.trim().split('\n');
    if(!lines?.length)return panel;
    const columns=lines.shift().split(',');
    const rows=lines.map(line=>line.split(','));
    const options=mission>=74?['ALL',...new Set(rows.map(r=>r[columns.indexOf(column)]))]:mission===71?['0','1','2','5','10']:mission===73?rows.map((r,i)=>String(i+1)):[...new Set(rows.map(r=>r[columns.indexOf(column)]))];
    function field(label,control){
      const wrapper=document.createElement('label');
      wrapper.textContent=label;
      wrapper.append(control);panel.append(wrapper);return control;
    }
    function choose(label,index){
      const list=document.createElement('select');
      for(const value of options)list.add(new Option(value,value));
      list.selectedIndex=index;return field(label,list);
    }
    const first=choose(firstLabel,0);
    let second;
    if(mission===69){
      second=document.createElement('input');second.type='number';second.min=0;
      second.value=rows[0][columns.indexOf('start_utc')];
      field('Minuta UTC do sprawdzenia',second);
    }else if(mission===70)second=choose('Drugie pytanie',1);
    const button=document.createElement('button');
    button.type='button';button.textContent='Wstaw próbę do konsoli';
    button.onclick=()=>{
      const input=document.getElementById('cmd');
      input.value=mission===76?'custodyview /evidence/intake.csv authority'+(first.value==='ALL'?'':' '+first.value):mission===77?'mailview /evidence/mail-exports.csv mailbox'+(first.value==='ALL'?'':' '+first.value):mission===78?'vaultview /evidence/imaging.csv writeblock'+(first.value==='ALL'?'':' '+first.value):mission===74?'patchrank /evidence/assets.csv /evidence/findings.csv'+(first.value==='ALL'?'':' '+first.value):mission===75?'controlaudit /evidence/scenarios.csv /evidence/observations.csv'+(first.value==='ALL'?'':' '+first.value):mission===71?'prioritydesk /evidence/queue.csv /evidence/owners.csv '+first.value
        :mission===72?'contextjoin /evidence/signals.csv /evidence/service-windows.csv '+first.value
        :mission===73?'ledgerstep /evidence/deliveries.csv /evidence/journal.csv '+first.value
        :mission===68?'waivercheck /evidence/applications.csv /evidence/controls.csv '+first.value
        :mission===69?'leaseview /evidence/leases.csv '+first.value+' '+second.value
        :'pairtest /evidence/questions.csv '+first.value+' '+second.value;
      input.scrollIntoView({block:'center'});input.focus();
    };
    panel.append(button);
    const hint=document.createElement('small');
    hint.textContent='Po połączeniu z archive uruchom polecenie klawiszem Enter. Zmień parametry i porównaj wynik.';
    panel.append(hint);
    return panel;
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
      if(row.forensic){
        const strip=document.createElement('div');strip.className='forensic-strip forensic-'+row.forensic.kind;
        for(const [index,value] of row.forensic.labels.entries()){
          const node=document.createElement('span');node.textContent=value;node.className='forensic-node';strip.append(node);
          if(index<row.forensic.labels.length-1){const edge=document.createElement('i');edge.setAttribute('aria-hidden','true');edge.textContent=row.forensic.kind==='mail'?'↔':'→';strip.append(edge);}
        }
        cell.append(strip);
      }
      if(row.measurements){
        const scale=Math.max(1,...rows.flatMap(r=>r.measurements.map(([,v])=>v)));
        for(const [name,value] of row.measurements){
          const line=document.createElement('label'),bar=document.createElement('meter');
          line.className='decision-measure';line.textContent=name+' · '+value;
          bar.min=0;bar.max=scale;bar.value=value;line.append(bar);cell.append(line);
        }
      }
      if(row.timeline){
        const {minute,windows}=row.timeline;
        const low=Math.min(minute,...windows.map(w=>+w[2]))-2;
        const high=Math.max(minute,...windows.map(w=>+w[3]))+2;
        const position=t=>100*(t-low)/(high-low);
        const track=document.createElement('div');track.className='decision-timeline';
        for(const w of windows){
          const interval=document.createElement('span');
          interval.className=w[5]==='YES'?'permitted':'pending';
          interval.style.left=position(+w[2])+'%';
          interval.style.width=(position(+w[3])-position(+w[2]))+'%';track.append(interval);
          const legend=document.createElement('small');legend.textContent=w[0]+' · ['+w[2]+', '+w[3]+') · '+w[4]+' · '+(w[5]==='YES'?'zatwierdzone':'bez zgody');cell.append(legend);
        }
        const marker=document.createElement('i');marker.style.left=position(minute)+'%';track.append(marker);
        track.setAttribute('aria-hidden','true');cell.append(track);
      }
      if(row.values)for(const [i,value] of row.values.entries()){
        const meter=document.createElement('meter');
        meter.min=0;meter.max=100;meter.value=value;
        meter.setAttribute('aria-label',(i?'Ważony':'Surowy')+' wynik '+row.id);
        cell.append(meter);
      }
      if(Number.isFinite(row.start)&&Number.isFinite(row.end)){const track=document.createElement('div'),bar=document.createElement('div');track.style.cssText='height:12px;background:#24394f;border-radius:4px;position:relative;overflow:hidden';const max=Math.max(1,...rows.map(r=>r.end||0));bar.style.cssText='height:100%;position:absolute;border-radius:4px;background:'+(row.pass?'#38bdf8':'#a78bfa');bar.style.left=(100*row.start/max)+'%';bar.style.width=(100*(row.end-row.start)/max)+'%';track.append(bar);cell.append(track)}
      grid.append(cell);
    }
    return grid;
  };
})();
