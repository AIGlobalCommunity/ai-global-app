(()=>{'use strict';const el=(tag,text,cls)=>{const n=document.createElement(tag);if(text!==undefined)n.textContent=text;if(cls)n.className=cls;return n};
function finaleWorkbench(mission,files) {
  const panel=el('section',undefined,'skill-card');
  const mode=el('select'), result=el('div');
  const selectLabel=['Widok ramki','Wybór progu','Kolejność meldunków'][mission-23];
  panel.append(el('h3',['Czytnik rastra','Porównanie progów modelu','Dziennik zmiany'][mission-23]));
  mode.setAttribute('aria-label',selectLabel);
  const file=['frame.txt','validation.csv','dispatch.txt'][mission-23];
  const lines=files['/evidence/'+file].split('\n').slice(1);
  const options=mission===23?['Piksele','Zapis bitowy']:mission===24?lines.map(line=>'Próg '+line.split(',')[0]):['Kolejność odbioru','Czas zdarzenia UTC'];
  for(const name of options)mode.append(el('option',name));
  function paint(){
    result.replaceChildren();
    if(mission===23){
      for(const line of lines){
        const [label,row]=line.split(' ');
        result.append(el('pre',label+'   '+Array.from(row,bit=>mode.selectedIndex?(bit==='X'?'1':'0'):(bit==='X'?'■':'·')).join(' ')));
      }
    }else if(mission===24){
      const counts=lines[mode.selectedIndex].split(',').slice(1);
      ['Trafienia (TP)','Fałszywe alarmy (FP)','Przeoczenia (FN)','Poprawnie pominięte (TN)'].forEach((label,i)=>result.append(el('p',label+' · '+counts[i])));
    }else{
      const records=lines.slice();
      if(mode.selectedIndex)records.sort((a,b)=>Number(a.match(/m=(\d+)/)[1])-Number(b.match(/m=(\d+)/)[1]));
      for(const record of records)result.append(el('p',record));
    }
  }
  mode.onchange=paint;panel.append(mode,result);paint();return panel;
}
function shadowWorkbench(mission,files){
  const panel=el('section',undefined,'skill-card');
  const names=['Mapa torów','Próbnik kolejki','Inspektor eksportu'];
  const select=el('select'), output=el('p');
  const label=names[mission-26];
  panel.append(el('h3',label));select.setAttribute('aria-label',label);
  const path=['topologia.txt','pomiary.csv','projekty.csv'][mission-26];
  const lines=files['/evidence/'+path].split('\n');
  const records=mission===26?lines:lines.slice(1);
  for(const line of records)select.append(el('option',mission===26?line.split(':')[0]:mission===27?'Okno '+line.split(',')[0]:line.split(',')[0]));
  function show(){
    const line=records[select.selectedIndex];
    if(mission===26)output.textContent=line.split(': ')[1].split(' → ').join('  →  ');
    else if(mission===27){const [windowId,input,limit]=line.split(',');output.textContent='Okno '+windowId+' · odbiór '+input+' MiB · dostępna wysyłka '+limit+' MiB';}
    else{const [,partner,fields]=line.split(',');output.textContent='Odbiorca '+partner+' · pola '+fields.split('+').join(', ');}
  }
  select.onchange=show;panel.append(select,output);show();return panel;
}
function simulationWorkbench(m,files){
  const board=JSON.parse(files['/evidence/board.json']),language=m===37;
  const panel=el('section',undefined,'skill-card'),output=el('div');
  panel.append(el('h3',language?'Laboratorium routingu zgłoszeń':'Komisja kwalifikacyjna · próba w ciemno'));
  function control(label,options){
    const wrapper=el('label',label+' '),select=el('select');
    options.forEach(value=>select.append(new Option(value,value)));
    wrapper.append(select);panel.append(wrapper);return select;
  }
  const left=control(language?'Słowo kluczowe':'Minimum · dowody',language?board.tokens:[1,2,3,4,5]);
  const right=control(language?'Wyjątek':'Minimum · odtwarzalność',language?['brak','anuluj','pilne']:[1,2,3,4,5]);
  const run=el('button',language?'Przetestuj regułę':'Przeprowadź kwalifikację');
  run.type='button';output.setAttribute('aria-live','polite');panel.append(run,output);
  function show(simulate){
    output.replaceChildren();
    for(const row of board.samples){
      const words=language?row[1].toLowerCase().split(/\s+/):[];
      const predicted=language?(words.includes(left.value)&&!words.includes(right.value)?'DPO':'SOC'):(row[1]>=Number(left.value)&&row[2]>=Number(right.value)?'TAK':'NIE');
      const reference=row.at(-1);
      const card=el('article',undefined,'skill-card');
      card.append(el('strong',row[0]),el('p',language?row[1]:'Dowody '+row[1]+' / 5 · Odtwarzalność '+row[2]+' / 5'));
      card.append(el('small',simulate?'Wynik '+predicted+' · wzorzec '+reference+' · '+(predicted===reference?'zgodność':'rozbieżność'):'Wzorzec komisji: '+reference));
      output.append(card);
    }
  }
  left.onchange=right.onchange=()=>show(false);run.onclick=()=>show(true);show(false);return panel;
}
function fieldWorkbench(m,files){
  const spec=JSON.parse(files['/evidence/field.json']), panel=el('section',undefined,'skill-card');
  const log=el('p');log.setAttribute('role','status');
  if(m===39){
    let route=[];
    panel.append(el('h3','Planista czterech tygodni'),el('p','Dodaj moduły do kalendarza i obserwuj zależności oraz koszt czasu.'));
    function preview(){
      let skill='START',weeks=0,broken=false;
      for(const row of route){broken ||= row[2]!==skill;skill=row[3];weeks+=row[4]}
      log.textContent=(route.map(r=>r[0]).join(' → ')||'START')+' · '+weeks+'/4 tyg. · '+(broken?'brak kwalifikacji wejściowej':weeks>4?'przekroczony termin':'uzyskany poziom '+skill);
    }
    for(const row of spec.items){
      const button=el('button',row[0]+' · '+row[1]+' · '+row[2]+' → '+row[3]+' · '+row[4]+' tyg.');
      button.onclick=()=>{if(!route.includes(row))route.push(row);preview()};panel.append(button);
    }
    const back=el('button','Cofnij moduł');back.onclick=()=>{route.pop();preview()};panel.append(back);preview();
  }else{
    panel.append(el('h3','Sonda odcinkowa'),el('p','Wybierz węzeł i port, aby zbadać sąsiednie połączenia.'));
    const nodes=el('select'),ports=el('select');
    nodes.setAttribute('aria-label','Węzeł pomiarowy');ports.setAttribute('aria-label','Port sondy');
    for(const id of [...new Set(spec.items.flatMap(row=>row.slice(0,2)))].sort())nodes.append(new Option(id,id));
    for(const port of [443,6514])ports.append(new Option(port,port));
    const probe=el('button','Wyślij sondę');
    probe.onclick=()=>{const edges=spec.items.filter(r=>r[0]===nodes.value);log.textContent=edges.map(r=>r[0]+' → '+r[1]+' ('+r[2]+'): '+(r[3]===Number(ports.value)?'ACK':'brak odpowiedzi')).join(' · ')||'Węzeł końcowy.'};
    panel.append(nodes,ports,probe);
  }
  panel.append(log);return panel;
}
function fieldDecision(root,mission,stage,files,prompt,submit){
  const choices=JSON.parse(files['/evidence/field.json']).choices[stage];
  const count=(mission===43?[2,2,1]:mission===40?[3,3,1]:[3,2,1])[stage],selected=[];
  const section=el('section',undefined,'field-decision'),status=el('p'),confirm=el('button','Zatwierdź decyzję'),undo=el('button','Cofnij wybór');
  section.append(el('h4',prompt));status.setAttribute('aria-live','polite');
  function update(){status.textContent=selected.join(' → ')||'Wybierz pierwszy element';confirm.disabled=selected.length!==count;undo.disabled=!selected.length}
  for(const token of choices){
    const btn=el('button',token);btn.onclick=()=>{if(selected.length<count&&!selected.includes(token))selected.push(token);update()};section.append(btn);
  }
  undo.onclick=()=>{selected.pop();update()};confirm.onclick=()=>{for(const btn of section.querySelectorAll('button'))btn.disabled=true;submit(selected.join('|'))};
  section.append(status,undo,confirm);root.append(section);update();
}
function pulseWorkbench(files){
 const events=JSON.parse(files['/evidence/field.json']).events,panel=el('section',undefined,'skill-card');
 panel.append(el('h3','Stół prób monitoringu'),el('p','Najpierw odtwórz harmonogram bazowy. Następnie zmień jeden parametr i sprawdź wpływ na wykrycia i koszt.'));
 function setting(label,values,initial){
  const wrapper=el('label',label+' '),control=el('select');
  for(const value of values)control.append(new Option(value+' s',value));
  control.value=initial;wrapper.append(control);panel.append(wrapper);return control;
 }
 const interval=setting('Interwał',[2,4,8],4),phase=setting('Faza',[0,1,2,3],0);
 const run=el('button','Uruchom próbę'),result=el('div');result.setAttribute('aria-live','polite');
 run.onclick=()=>{
  const times=Array.from({length:24},(_,i)=>i).filter(i=>i>=Number(phase.value)&&(i-phase.value)%interval.value===0);
  result.replaceChildren(el('p','Próbki ('+times.length+'): '+times.join(', ')));
  for(const [id,t] of events)result.append(el('p',id+' · referencja '+t+' s · '+(times.includes(t)?'wykryty':'pominięty')));
 };
 panel.append(run,result);return panel;
}
function replayLab(m,files){
  const samples=JSON.parse(files['/evidence/field.json']).samples,panel=el('section',undefined,'skill-card'),out=el('div');
  const menu=(label,opts)=>{const box=el('label',label+' '),control=el('select');for(const opt of opts)control.append(new Option(opt,opt));box.append(control);panel.append(box);return control};
  if(m===41){
    panel.append(el('h3','Rejestrator zdarzeń'),el('p','Przesuwaj czas, następnie przetestuj oba pola sygnatury na zarejestrowanych anomaliach BURST.'));
    const rows=[...samples].sort((a,b)=>a[1]-b[1]),clock=el('input');clock.type='range';clock.min=0;clock.max=rows.length-1;clock.value=0;clock.setAttribute('aria-label','Pozycja nagrania');panel.append(clock);
    const proto=menu('Protokół',['Wszystkie','DNS','HTTP']),zone=menu('Strefa',['Wszystkie','EDGE','LAB']);
    function draw(){out.replaceChildren();let matches=0;for(const r of rows.slice(0,Number(clock.value)+1)){const hit=r[3]==='BURST'&&(proto.value==='Wszystkie'||r[2]===proto.value)&&(zone.value==='Wszystkie'||r[4]===zone.value);if(hit)matches++;out.append(el('p',(hit?'● ':'')+r.join(' · ')))}out.append(el('strong','Dopasowania BURST: '+matches))}
    clock.oninput=proto.onchange=zone.onchange=draw;draw();
  }else{
    panel.append(el('h3','Audyt kart decyzji'),el('p','Odsłoń decyzję, porównaj ją z oceną eksperta i przypisz do komórki macierzy. Możesz poprawić przypisanie.'));
    const group=menu('Zmiana',['NOC','DZIEN']),labels=['TP','FP','FN','TN'],assign=new Map(),revealed=new Set();
    function draw(){out.replaceChildren();const totals=Object.fromEntries(labels.map(k=>[k,0]));for(const [id,g,truth,pred] of samples.filter(r=>r[1]===group.value)){const card=el('article',undefined,'skill-card'),flip=el('button',id+' · odsłoń');flip.onclick=()=>{revealed.add(id);draw()};card.append(flip);if(revealed.has(id)){card.append(el('p','Incydent: '+truth+' · Alarm operatora: '+pred));for(const key of labels){const b=el('button',key);b.setAttribute('aria-pressed',String(assign.get(id)===key));b.onclick=()=>{assign.set(id,key);draw()};card.append(b)}}if(assign.has(id))totals[assign.get(id)]++;out.append(card)}const rate=n=>n?(100*totals.TP/n).toLocaleString('pl-PL',{maximumFractionDigits:1})+'%':'brak mianownika';out.append(el('p','Przypisane karty: '+Object.values(totals).reduce((a,b)=>a+b,0)+'/8 · Precision: '+rate(totals.TP+totals.FP)+' · Recall: '+rate(totals.TP+totals.FN)));out.prepend(el('strong','Twoja macierz · '+labels.map(k=>k+' '+totals[k]).join(' · ')))}
    group.onchange=draw;draw();
  }
  panel.append(out);return panel;
}
function networkCommands(files){
  return ['connect archive','ls /evidence',...Object.keys(files).sort().map(path=>'cat '+path)];
}
function networkWorkbench(files){
  const panel=el('section',undefined,'skill-card'), select=el('select'), table=el('table');
  panel.append(el('h3','Inspektor dokumentacji zmiany'),select,table);
  const terminal=el('details');
  terminal.append(el('summary','Polecenia konsoli'),el('pre',networkCommands(files).join('\n')));
  panel.append(terminal,el('p','Zatwierdź trzy etapy raportu, a następnie prześlij otrzymaną flagę w polu FLAG.'));
  select.setAttribute('aria-label','Tabela dowodów');
  for(const path of Object.keys(files).filter(name=>name.endsWith('.csv'))){
    const option=el('option',path.split('/').pop()); option.value=path; select.append(option);
  }
  function show(){
    table.replaceChildren();
    for(const [index,line] of files[select.value].split('\n').entries()){
      const row=table.insertRow();
      for(const field of line.split(','))row.append(el(index?'td':'th',field));
    }
  }
  select.onchange=show;show();return panel;
}
function consoleWorkbench(m){
 const cfg={"65":{"title":"Tender Fortress","accent":"#fbbf24","phases":["Bramki przetargowe","Portfel zabezpieczeń","Dowody odbiorowe"],"tools":["tendercheck /evidence/offers.csv LIMIT_H","covercheck /evidence/controls.csv ID ID ...","csvgroup FILE COLUMN"]},"66":{"title":"Recovery Clock","accent":"#38bdf8","phases":["Business Impact Analysis","Harmonogram równoległy","Test RTO/RPO"],"tools":["biacalc /evidence/impact.csv","criticalpath /evidence/jobs.csv","recoverycheck /evidence/recovery.csv ID RTO RPO"]},"67":{"title":"Incident Chronicle","accent":"#f472b6","phases":["Oś czasu","Potwierdzony zakres","Sprostowanie"],"tools":["chronicle /evidence/events.csv ID_SPRAWY","scopecheck /evidence/scope.csv ID_SPRAWY [KOREKTY]"]},"62": {"title": "Dispatch Window", "accent": "#ffbe63", "phases": ["Mandat redakcji", "Koszt ujawnienia", "Sprostowanie"], "tools": ["bulletin /evidence/claims.csv PARTNER 12", "cat /evidence/mandate.csv"]}, "63": {"title": "Acceptance Bay", "accent": "#77e5ca", "phases": ["Macierz wymagań", "Próba szczytowa", "Ponowny odbiór"], "tools": ["benchgap /evidence/bench.csv /evidence/limits.csv", "cat /evidence/contract.txt"]}, "64": {"title": "Denominator Shift", "accent": "#bd9cff", "phases": ["Paradoks średniej", "Stałe wagi", "Spóźnione sprawy"], "tools": ["cohortmix /evidence/performance.csv 50", "cat /evidence/weights.csv"]},59:{"title": "Echo Desk", "accent": "#f9b950", "phases": ["Pochodzenie informacji", "Wycofany meldunek", "Decyzja dyżurnego"], "tools": ["lineage /evidence/reports.csv /evidence/origins.csv", "cat /evidence/desk.txt"]},60:{"title": "Hypothesis Room", "accent": "#ba9bff", "phases": ["Konkurencyjne hipotezy", "Budżet eksperymentu", "Zapieczętowany pomiar"], "tools": ["contrast /evidence/models.csv /evidence/first-shift.csv", "cat /evidence/case.txt"]},61:{"title": "Quiet Watch", "accent": "#52d6df", "phases": ["Wskaźnik ekspozycji", "Selekcja alarmów", "Cisza czy luka?"], "tools": ["incidence /evidence/windows.csv", "cat /evidence/watch.txt"]},44:{title:'SENSOR ACADEMY / OT TUNING',accent:'#39e6ba',phases:['Macierz alarmów','Kalibracja reguł','Próba ślepa'],tools:['sensorcheck FILE ZONE THRESHOLD','csvgroup FILE COLUMN']},45:{title:'HARDENING GRID / HOST CONTROL',accent:'#c39aff',phases:['Audyt 24 kontroli','Plan bez restartu','Odbiór usług'],tools:['csvwhere FILE COLUMN VALUE','csvgroup FILE COLUMN','csvsum FILE COLUMN']},46:{title:'SHIELD ROLLOUT / CHANGE CONTROL',accent:'#ffbf69',phases:['Zakres infrastruktury','Łańcuch operacji','Niezależna akceptacja'],tools:['csvwhere FILE COLUMN VALUE [COLUMN VALUE ...]','csvsum FILE COLUMN [COLUMN ...]','csvgroup FILE COLUMN']},47:{title:'RELAY TRIAGE / RESOURCE ALLOCATION',accent:'#38bdf8',phases:['Zapotrzebowanie','Symulacja alokacji','Odbiór SLA'],tools:['csvwhere FILE COLUMN VALUE','alloccheck FILE ID ID ID','comparecsv FILE LEFT RIGHT']},48:{title:'ROUTE LABYRINTH / NETWORK RECOVERY',accent:'#fb7185',phases:['Trasa bazowa','Awaria odcinka','Niepełna telemetria'],tools:['routecheck FILE PATH MINCAP','csvgroup FILE COLUMN']},49:{title:'OUTLIER CLINIC / TRAINING ANALYTICS',accent:'#a3e635',phases:['Oczyszczenie pomiaru','Dobór modułu','Transfer kompetencji'],tools:['iqrcheck FILE COLUMN','csvwhere FILE COLUMN VALUE','csvgroup FILE COLUMN']},50:{title:'ASSURANCE MATRIX / TECHNICAL ACCEPTANCE',accent:'#facc15',phases:['Zakres ryzyka','Plan niezależnych testów','Odbiór techniczny'],tools:['csvwhere FILE COLUMN VALUE','testplan FILE ID ID ID ID','csvgroup FILE COLUMN']},51:{title:'SCRIPT SENTINEL / MONITORING DSL',accent:'#22d3ee',phases:['Budowa reguły','Nowy strumień','Próba ślepa'],tools:['runrule FILE ZONE=X AND SEVERITY=Y AND COUNT>=N','csvgroup FILE COLUMN']},52:{title:'EVIDENCE FOUNDRY / FORENSIC ACQUISITION',accent:'#e879f9',phases:['Wybór stanowiska','Integralność kopii','Łańcuch przejęcia'],tools:['csvwhere FILE COLUMN VALUE','sha256sum FILE','digestmatch FILE FILE ...']},53:{title:'SESSION MOSAIC / CORRELATION CENTER',accent:'#38bdf8',phases:['Korelacja źródeł','Zakres incydentu','Test izolacji'],tools:['correlate AUTH PROXY ENDPOINT','csvwhere FILE COLUMN VALUE','csvsum FILE COLUMN']},54:{title:'LEDGER ECLIPSE / HASH CHAIN',accent:'#f59e0b',phases:['Weryfikacja łańcucha','Zaufana kotwica','Potwierdzenie źródeł'],tools:['chaincheck FILE','sha256text TEXT','csvgroup FILE COLUMN']},55:{title:'READ-ONLY VAULT / VIRTUAL FORENSICS',accent:'#a78bfa',phases:['Geometria partycji','Odczyt i SHA-256','Zabezpieczenie raportu'],tools:['vmount PARTITION','vread OFFSET LENGTH','vhash OFFSET LENGTH']},56:{title:'SUPPLY CHAIN ATLAS / DEPENDENCY GRAPH',accent:'#22d3ee',phases:['Graf zależności','Dobór kontroli','Odbiór dostawcy'],tools:['depscan GRAPH SERVICES COMPONENT','csvwhere FILE COLUMN VALUE','csvgroup FILE COLUMN']},57:{title:'POLICY COLLISION / FIREWALL SIMULATOR',accent:'#fb7185',phases:['Audyt przepływów','Porównanie reguł','Niezależna próba'],tools:['policytest RULES FLOWS','csvgroup FILE COLUMN']},58:{title:'PRIVACY LENS / RISK ASSESSMENT',accent:'#34d399',phases:['Minimalizacja danych','Ryzyko rezydualne','Ocena skuteczności'],tools:['csvwhere FILE COLUMN VALUE','riskcalc FILE','csvgroup FILE COLUMN']}}[m];
 const panel=el('section',undefined,'skill-card console-lab');panel.style.setProperty('--console-accent',cfg.accent);
 const top=el('div',undefined,'console-lab-title');top.append(el('small','GENESIS SECURE LAB · OP '+m),el('h3',cfg.title),el('p','Docelowy czas: ok. 30 min · dane indywidualne · trzy etapy serwerowe'));panel.append(top);
 const goals={"65":"Ocenić oferty zgodnie z wymaganiami bezpieczeństwa łańcucha dostaw, porównać całkowite koszty, dobrać zestaw kontroli i rozstrzygnąć odbiór na podstawie pokwitowań.","66":"Wyznaczyć RTO/RPO na podstawie uproszczonej analizy BIA, zaplanować równoległe odtwarzanie usług z zależnościami oraz zweryfikować wyniki prób przywracania.","67":"Zrekonstruować chronologię potwierdzonego incydentu, odróżnić obserwację od potwierdzonego wpływu i opracować raport zarządczy uwzględniający wiarygodne sprostowania.","62": "Zbudować minimalny meldunek dla partnera z potwierdzonych informacji i rozstrzygnąć, czy po wycofaniu dowodu można go wysłać.", "63": "Ocenić zgodność produktu z wymaganiami umowy i podjąć decyzję odbiorową na podstawie powtarzalnych pomiarów.", "64": "Wykryć pozorną poprawę wskaźnika bezpieczeństwa, oddzielić wpływ struktury spraw i poprawić wynik po audycie mianownika.",59:"Odróżnić niezależne potwierdzenie od przedruku i skorygować ocenę zagrożenia po wycofaniu źródła.",60:"Wybrać pomiar odróżniający dwie wiarygodne hipotezy i wskazać dowód, który rozstrzyga sprawę.",61:"Porównać aktywność po normalizacji do ruchu i ocenić, czy jakość telemetrii pozwala zamknąć obserwację.","56":"Zidentyfikować pośrednie zależności krytycznych usług od dostawcy, dobrać uzasadnione kontrole łańcucha dostaw oraz ocenić dowody ich skuteczności przed zatwierdzeniem.","57":"Wyjaśnić znaczenie kolejności reguł i domyślnej odmowy, wykryć nadmierne uprawnienia oraz zweryfikować politykę filtrowania na niezależnych przepływach.","58":"Zastosować minimalizację danych i ograniczenie retencji, policzyć ryzyko rezydualne, wybrać adekwatne zabezpieczenia i udokumentować decyzję o ponownym przeglądzie.","53":"Skorelować zdarzenia uwierzytelnienia, proxy i stacji końcowej według sesji, urządzenia oraz czasu; policzyć potwierdzony zakres incydentu i uzasadnić decyzję o eskalacji.","54":"Samodzielnie zweryfikować łańcuch skrótów SHA-256, odróżnić wewnętrznie spójną kopię od kopii zgodnej z zaufaną kotwicą i oprzeć decyzję na niezależnych źródłach.","55":"Przeliczyć sektory na bajty, bezpiecznie otworzyć syntetyczną partycję w trybie RO, odczytać i zweryfikować skrót wybranego zakresu danych oraz udokumentować jego zachowanie."};if(goals[m]){const goal=el('section',undefined,'console-goal');goal.append(el('h4','Cel ćwiczenia'),el('p',goals[m]));panel.append(goal)}
 const phase=el('div',undefined,'console-phase-grid');const cards=cfg.phases.map((name,i)=>{const card=el('div',undefined,'console-phase');card.append(el('small','ETAP '+(i+1)),el('strong',name),el('span',i===0?'AKTYWNY':'ZABLOKOWANY'));card.dataset.state=i===0?'active':'locked';phase.append(card);return card});panel.append(phase);
 const guide=el('div',undefined,'console-guide');guide.append(el('h4','Stanowisko operatora'),el('p','Materiały są dostępne w konsoli, na hoście archive. Nowe pliki pojawiają się po zatwierdzeniu etapu. Rozpocznij od:'));
 const cmds=el('div',undefined,'console-command-list');for(const cmd of ['scan','connect archive','ls /evidence','cat /evidence/NAZWA_PLIKU',...cfg.tools])cmds.append(el('code',cmd));guide.append(cmds);
 const focus=el('button','Przejdź do konsoli');focus.type='button';focus.onclick=()=>{const input=document.getElementById('cmd');input?.scrollIntoView({block:'center',behavior:'smooth'});input?.focus({preventScroll:true})};guide.append(focus);panel.append(guide);if(m>=62&&m<=64){const prompts=[["Partner czeka na komunikat przed końcem dyżuru. Zapisz podstawę każdego z trzech twierdzeń oraz po jednym odrzuconym dowodzie z powodem wykluczenia.", "Zbuduj dwie konkurencyjne wersje depeszy. Porównaj ich ekspozycję i kompletność. Sprawdź, co zależy od reguły rozstrzygania remisu.", "Przygotuj jednozdaniowy komunikat dla partnera i osobną notę dla redakcji o wycofanym dowodzie."], ["Wybierz jeden nieudany odbiór pomimo dobrego czasu i jeden mimo prawidłowego podpisu. Wskaż klauzulę wymagania, która je rozdziela.", "Rozpisz próbki PEAK w kolejności czasu przywrócenia. Sprawdź, czy średnia zamiast maksimum mogłaby zmienić decyzję.", "Sporządź protokół odbioru z identyfikatorami zaliczonych pokwitowań oraz uzasadnieniem odrzucenia pozostałych."], ["Zrekonstruuj wynik każdej grupy osobno. Wyjaśnij zarządowi, jak możliwa jest poprawa łączna przy spadku w obu grupach.", "Uruchom cohortmix dla wag 0, 50 i 100, a następnie dla wag organizacji. Zapisz, które porównanie można uczciwie wykorzystać w premii zespołu.", "Ustal, do którego licznika i mianownika trafiają późne sprawy. Przygotuj kartę definicji miernika: populacja, okres, wagi i reguła ponownego przeliczenia."]][m-62];const log=el("details");log.append(el("summary","Karta pracy · przygotuj uzasadnienie"));prompts.forEach((v,i)=>log.append(el("h4",cfg.phases[i]),el("p",v)));panel.append(log)}if(m>=59&&m<=61)panel.append(window.genesisIntelNotebook(m));if(m>=65&&m<=67){const notes=el('details');notes.append(el('summary','Karta pracy · analiza i uzasadnienie'));const prompts={65:['Odrzuć oferty niespełniające bramek i zapisz powód.','Zbuduj dwa pełne zestawy kontroli, porównaj koszt.','Zapisz decyzję z identyfikatorami wadliwych pokwitowań.'],66:['Wyjaśnij różnicę RTO i RPO.','Rozrysuj gałęzie równoległe oraz punkt synchronizacji; porównaj sumę i ścieżkę krytyczną.','Wskaż próby naruszające RTO, RPO albo podpis.'],67:['Zbuduj oś czasu i zapisz źródła.','Oddziel liczbę zaobserwowanych od potwierdzonych zasobów.','Wyjaśnij zmianę priorytetu i powód odrzucenia niezweryfikowanej korekty.']}[m];prompts.forEach((v,i)=>notes.append(el('h4',cfg.phases[i]),el('p',v)));panel.append(notes)}
 const telemetry=el('div',undefined,'console-telemetry');telemetry.setAttribute('aria-live','polite');telemetry.append(el('h4','Telemetria z konsoli'),el('p','Wyniki analizy pojawią się po wykonaniu polecenia analitycznego.'));panel.append(telemetry);
 const colors=['#39e6ba','#fb7185','#ffbf69','#78a8ff','#c39aff','#22d3ee'];
 function stageEvent(e){if(!panel.isConnected){document.removeEventListener('genesis:console-stage',stageEvent);return}if(e.detail.mission!==m)return;for(let i=0;i<cards.length;i++){const state=i<e.detail.stage?'done':i===e.detail.stage?'active':'locked';cards[i].dataset.state=state;cards[i].lastChild.textContent=state==='done'?'ZALICZONY':state==='active'?'AKTYWNY':'ZABLOKOWANY'}}
 function metricEvent(e){if(!panel.isConnected){document.removeEventListener('genesis:console-lab',metricEvent);return}if(e.detail.mission!==m)return;telemetry.replaceChildren(el('h4',e.detail.label));if(e.detail.assuranceRows)telemetry.append(window.genesisAssuranceBoard(e.detail.assuranceRows));if(e.detail.intelRows){
  const grid=el('div',undefined,'intel-evidence-grid');
  for(const [name,value,evidence] of e.detail.intelRows){
   const cell=el('article',undefined,'intel-evidence');
   const verdict=m===59?'rodzin źródłowych':m===60?'sprzeczności':'alarmów / 1000';
   cell.append(el('strong',name),el('span',value+' '+verdict),el('small',evidence));
   grid.append(cell);
  }
  telemetry.append(grid);
 }if(e.detail.network){const grid=el('div',undefined,'console-network-paths');for(const r of e.detail.network){const line=el('div',undefined,'console-path-row');line.append(el('strong',r.critical==='YES'?'KRYTYCZNA':'STANDARD'));for(const node of r.path)line.append(el('code',node));grid.append(line)}telemetry.append(grid)}if(e.detail.decisions){const grid=el('div',undefined,'console-decisions');for(const r of e.detail.decisions){const cell=el('div',undefined,'console-decision');cell.dataset.state=r.expected===r.actual?'pass':'fail';cell.append(el('small',r.id),el('strong',r.expected+' → '+r.actual),el('small','Reguła '+r.rule));grid.append(cell)}telemetry.append(grid)}if(e.detail.risks){const grid=el('div',undefined,'console-risk-grid');for(const r of e.detail.risks){const cell=el('div',undefined,'console-decision');cell.dataset.state=r.after<=5&&r.approved==='YES'?'pass':'fail';cell.append(el('small',r.risk+' / '+r.id),el('strong',r.before+' → '+r.after),el('small','Koszt '+r.cost+' · '+r.approved));grid.append(cell)}telemetry.append(grid)}const max=Math.max(1,...e.detail.metrics.map(r=>Math.abs(r[1])));e.detail.metrics.forEach(([label,value],i)=>{const row=el('div',undefined,'console-metric');const name=el('div',undefined,'console-metric-label');name.append(el('span',label),el('strong',String(value)));const meter=el('div',undefined,'console-meter');const bar=el('i');bar.style.width=(100*Math.abs(value)/max)+'%';bar.style.background=label==='FP'||label==='FN'||label.includes('OUTLIER')||label==='Deficyt'||label==='Awaria'||label==='FAIL'||label==='MISSING'?'#fb7185':colors[i%colors.length];meter.append(bar);row.append(name,meter);telemetry.append(row)})}
 document.addEventListener('genesis:console-stage',stageEvent);document.addEventListener('genesis:console-lab',metricEvent);
 return panel;
}
window.genesisCaseWorkbench={networkCommands,fieldDecision,questions:{"65":["Wskaż ofertę spełniającą wszystkie bramki o najniższym TCO. Raport ID_OFERTY|TCO.","Wybierz minimalny kosztowo zestaw zweryfikowanych kontroli pokrywający wszystkie ryzyka. Raport posortowane ID|KOSZT.","Sprawdź sześć pokwitowań wybranej oferty. Raport ID_OFERTY|FAIL|MISSING|AWARD albo HOLD."],"66":["Wskaż wymaganą usługę z najkrótszym dopuszczalnym czasem przerwy. Raport ID_USLUGI|RTO_MIN|RPO_MIN.","Wyznacz czas całej operacji i ścieżkę krytyczną. Raport MINUTY|ID>ID>... .","Oceń sześć prób właściwej usługi według RTO, RPO i podpisu. Raport ID_USLUGI|NIEZGODNE|READY albo REPLAN."],"67":["Zbuduj oś czasu czterech potwierdzonych faz właściwej sprawy. Raport cztery ID w kolejności czasu oddzielone |.","Oblicz potwierdzony zakres i priorytet. Raport ID_SPRAWY|WSZYSTKIE|KRYTYCZNE|HIGH albo MEDIUM.","Zastosuj wyłącznie wiarygodne korekty i przelicz meldunek. Raport ID_SPRAWY|WSZYSTKIE|KRYTYCZNE|HIGH albo MEDIUM."],"62": ["Zbierz uprawnione dowody do trzech wymaganych twierdzeń. Raport ID_C1|ID_C2|ID_C3.", "Zminimalizuj łączną ekspozycję pól dopuszczonych do publikacji. Raport posortowane ID|KOSZT.", "Zweryfikuj podpis sprostowania i zakres zamiennika. Raport CLAIM|ZAMIENNIK lub NONE|SEND lub HOLD."], "63": ["Wybierz dopuszczalny build i podaj zapas w T2. Raport BUILD|ZAPAS_MS.", "Oceń przywracanie pod obciążeniem. Raport LICZBA_PRÓB|NAJGORSZY_CZAS|PASS lub FAIL.", "Sprawdź niezależne pokwitowania po poprawce. Raport BUILD|LICZBA_WAŻNYCH|ACCEPT lub DEFER."], "64": ["Porównaj surowy KPI z kierunkiem zmiany w obu zespołach. Raport BASE|NOW|BOTH_UP lub BOTH_DOWN.", "Użyj wag audytowych dla obu okresów. Raport ważone BASE|NOW|RÓŻNICA w punktach procentowych.", "Uwzględnij późny import. Raport DODANE_SPRAWY|KPI_PO_KOREKCIE|MET lub MISSED."],59:["Zastosuj desk.txt do meldunków. Podaj SEKTOR|LICZBA_RODZIN.", "Sprawdź podpisane korekty. Raport WYCOFANA_RODZINA|LICZBA_PO_KOREKCIE|DECYZJA.", "Uwzględnij nową depeszę. Podaj SEKTOR|LICZBA_RODZIN|DECYZJA."],60:["Porównaj modele z wiarygodnymi obserwacjami. Podaj dwie nadal możliwe hipotezy alfabetycznie, rozdzielone |.", "Wybierz najtańszy dostępny test rozstrzygający. Raport TEST|SYGNAŁ|KOSZT.", "Podaj HIPOTEZA_POTWIERDZONA|ODRZUCONA_FINALISTKA|SYGNAŁ."],61:["Porównaj alarmy na tysiąc żądań. Raport SEKTOR|BASE|NOW.", "Oceń próbę triage. Raport SEKTOR|POTWIERDZONE_ALARMY|DECYZJA.", "Zbadaj pokrycie poszczególnych kanałów. Raport SUMA_RECEIVED|KANAŁY_PONIŻEJ_PROGU|DECYZJA."],"56":["Zidentyfikuj wszystkie krytyczne usługi zależne od komponentu wskazanego w supplier.txt. Podaj ID rosnąco oddzielone |.","Wybierz po jednej zweryfikowanej kontroli dla PROVENANCE, UPDATE, CONTINUITY. Raport trzy ID w tej kolejności|KOSZT.","Oceń supplier-retest.csv. Raport FAIL|MISSING|APPROVE albo HOLD."],"57":["Uruchom symulację current.csv dla flows.csv. Podaj ID błędnie dopuszczonych przepływów rosnąco oddzielone |.","Porównaj trzy zestawy policy-N.csv. Raport NAZWA_PLIKU|LICZBA_POPRAWNYCH.","Przetestuj wybrany zestaw na blind-flows.csv. Raport LICZBA_NIEZGODNOSCI|DEPLOY albo HOLD."],"58":["Porównaj data-inventory.csv z privacy-policy.txt. Podaj wszystkie niezgodne ID rosnąco oddzielone |.","Oblicz ryzyko rezydualne opcji z treatments.csv. Raport trzy ID w kolejności R1|R2|R3|KOSZT.","Oceń privacy-retest.csv. Raport LICZBA_NIEZGODNOSCI|APPROVE albo REVIEW."],"53":["Skoreluj auth.csv, proxy.csv, endpoint.csv zgodnie z correlation.txt. Raport SESSION|ODSTEP_S.","Z exports.csv policz COMPLETE na VAULT dla właściwej sesji. Raport SESSION|LICZBA|SUMA_BYTES.","Sprawdź containment.csv i politykę. Raport SESSION|LICZBA_FAIL|MONITOR albo ESCALATE."],"54":["Przelicz łańcuch ledger.csv, sprawdź prev i digest. Podaj pierwszy błędny ID_REKORDU|SEQ.","Sprawdź trzy kopie i anchor.txt. Raport NAZWA_PLIKU|LAST dla zgodnej kopii.","Oceń independent.csv. Raport ID_REKORDU|LICZBA_MISSING|RESTORE albo HOLD."],"55":["Wybierz partycję EVIDENCE RO z partitions.csv. Raport ID_PARTYCJI|OFFSET_BYTES|LENGTH_BYTES.","Użyj vmount, vread, vhash i index.csv. Podaj ID_PLIKU|SHA256 dla rekordu DELETED z TYPE=EXPORT.","Porównaj reports.csv ze skrótem. Raport ID_PLIKU|ID_KOPII|PRESERVE."],"50":["Z requirements.csv wybierz wymagania risk>=8 oraz mandatory=YES. Raport wszystkie ID rosnąco oddzielone |.","Z test-catalog.csv wybierz minimalny kosztowo niezależny zestaw FULL, po jednym teście na wymaganie. Raport cztery ID w kolejności wymagań|SUMA_MIN.","Z observations.csv zlicz oddzielnie FAIL i MISSING. Raport FAIL|MISSING|ACCEPT albo HOLD."],"51":["Zbuduj i przetestuj regułę DSL na labeled-events.csv. Raport STREFA|POZIOM|PROG.","Uruchom zatwierdzoną regułę na live-events.csv. Raport LICZBA_ALARMOW|ID_ALARMOW w kolejności ID (separator |), przy braku 0|BRAK.","Uruchom tę samą regułę na blind-events.csv. Raport FP|FN|DEPLOY albo TUNE."],"52":["Porównaj workstations.csv z acquisition-policy.txt. Podaj ID jedynego właściwego stanowiska.","Z copies.csv i manifest.txt wybierz kopię RO, SIGNED oraz o identycznym SHA-256. Raport ID_KOPII|SHA256.","Sprawdź transfers.csv. Raport ID_KOPII|LICZBA_BRAKUJACYCH|PRESERVE albo QUARANTINE."],"47":["Z services.csv oblicz sumy demand dla usług CRITICAL: EDGE|CORE|ARCH.","Wybierz po jednym certyfikowanym przekaźniku na strefę, pokrywając zapotrzebowanie i minimalizując koszt. Raport ID_EDGE|ID_CORE|ID_ARCH|KOSZT.","Z failover.csv zlicz wszystkie okna served < demand. Podaj LICZBA_DEFICYTOW|ACCEPT albo ESCALATE."],"48":["Wyznacz najkrótszą trasę S do T o capacity >= 8 i wyłącznie UP. Raport WĘZEŁ>WĘZEŁ>...|SUMA_MS.","Na podstawie links-retest.csv powtórz dobór trasy po awarii. Raport TRASA|SUMA_MS.","Z samples.csv policz braki i zbyt wolne obserwacje według acceptance.txt. Raport MISSING|SLOW|ACCEPT albo HOLD."],"49":["Wyznacz wartości odstające w calibration.csv metodą Tukeya i medianę po ich usunięciu. Podaj dwa ID rosnąco|MEDIANA.","Na podstawie attempts.csv wybierz moduł dla najczęstszej kategorii błędu: KOMPETENCJA|LICZBA_FAIL|MODUL.","Z transfer.csv oblicz medianę po oczyszczeniu, spadek mediany i liczbę poprawnych prób. Raport MEDIANA_NOWA|SPADEK|PASS|EXPAND albo REVISE."],"44":["Z policy.txt odczytaj konfigurację bazową i oblicz TP|FP|FN|TN dla baseline.csv.","Na podstawie rules.csv porównaj wszystkie reguły. Podaj ID_REGULY|TP|FP|FN dla jedynej zgodnej z polityką.","Zastosuj wybraną regułę do blind.csv bez dostrajania. Podaj TP|FP|FN|DOPUSC albo ODROCZ."],"45":["Porównaj inventory.csv, policy.txt i exceptions.csv. Podaj wszystkie niezgodne ID rosnąco po identyfikatorze, oddzielone |; pomiń ważny wyjątek.","Dobierz dokładnie trzy pakiety z packages.csv bez restartu, pokrywające wszystkie niezgodności. Podaj trzy ID rosnąco|SUMA_MIN.","Odczytaj verification.csv. Podaj LICZBA_PASS|LICZBA_FAIL|ZATWIERDZ albo COFNIJ."],"46":["Przefiltruj assets.csv według trzech warunków z scope.txt. Podaj wszystkie właściwe ID rosnąco po identyfikatorze, oddzielone |.","Z actions.csv wybierz pięć zatwierdzonych czynności i ułóż je według zależności AFTER. Podaj pięć ID w kolejności wykonania|SUMA_MIN.","Odczytaj measurements.csv oraz acceptance.txt. Podaj SUMA_GORNA|LICZBA_NARUSZEN|RELEASE albo ROLLBACK."],"43":["Wybierz identyfikatory pominiętych zdarzeń w kolejności czasu.","Wybierz interwał i fazę spełniające warunki ćwiczenia.","Czy powtórka uzasadnia dopuszczenie harmonogramu?"],"41": ["Złóż chronologię incydentu z trzech identyfikatorów zdarzeń.", "Skonstruuj sygnaturę BURST: wybierz protokół i strefę.", "Oceń próbę nowego sensora: wdrożyć czy dostroić?"], "42": ["Wybierz słabszą zmianę, jej liczbę FN i liczbę TP.", "Dobierz temat treningu i miarę transferu.", "Zdecyduj o rozszerzeniu programu po niezależnej próbie."],"39": ["Zbuduj i zatwierdź kolejność trzech modułów mieszczących się w terminie.", "Wskaż po kolei poziomy wejściowe dyżuru i samodzielnej próby.", "Zdecyduj, czy po komunikacie mentora utrzymać kalendarz."], "40": ["Odtwórz kolejno trzy węzły zapasowej drogi archiwizacji.", "Wskaż początek i koniec niedziałającego odcinka oraz wymagany port TCP.", "Zdecyduj, czy wynik po korekcie pozwala przywrócić tor."],"37": ["Zapisz SŁOWO_KLUCZOWE|SŁOWO_WYKLUCZAJĄCE dla reguły zgodnej z próbkami.", "Podaj STREFA_PUBLICZNA|WYMAGANE_POLE zgodnie z kontraktem XML.", "Podaj REF|NIEDOZWOLONE_POLE|DECYZJA. Wpisz BRAK przy braku naruszenia; decyzja DPO albo PUBLIKUJ."], "38": ["Podaj MINIMUM_DOWODY|MINIMUM_ODTWARZALNOŚĆ zgodne z wzorcem komisji.", "Zbuduj opis roli z katalogu: ZADANIE_OCENY|UMIEJĘTNOŚĆ_WYMAGAŃ.", "Rozstrzygnij odwołanie: ID|UZNANY_WYNIK_DOWODÓW|DECYZJA. Wpisz DOPUSC albo ODROCZ."],"35": ["Podaj HOST|SEKUNDA_UTC|UNIKALNE_BAJTY_DO_ARCH.", "Podaj ID obrazów dla właściwej migawki: WYBRANY|ODRZUCONY_ZA_SIEĆ|ODRZUCONY_ZA_DYSK.", "Podaj BRAKUJĄCE_SEKUNDY|DECYZJA. Wpisz ZAMKNIJ lub UZUPELNIJ."], "36": ["Podaj trzy ID zatwierdzonego łańcucha: SYMPTOM|DECYZJA|WERYFIKACJA.", "Podaj stare i nowe cele aliasów: STARA_DECYZJA|NOWA_DECYZJA|STARY_TEST|NOWY_TEST.", "Podaj NAJSŁABSZA_GRUPA|PROCENT|LICZEBNOŚĆ|DECYZJA. Wpisz PUBLIKUJ lub WSTRZYMAJ."],"33": ["Podaj BSSID|KANAŁ nadajnika spoza ewidencji podszywającego się pod sieć służbową.", "Z raportu kontrolera podaj PRÓBY|UDANE.", "Podaj BSSID|OCENA. Wpisz POTWIERDZONE, jeśli doszło do połączenia, lub BRAK."], "34": ["Podaj ZAPIS|INTERFEJS dla alertu z godziny 10:15.", "Podaj identyfikator sesji oraz sumę bajtów jej ramek: SESJA|BAJTY.", "Podaj SESJA|ZAPISANE_BAJTY|OCENA. Wpisz ZAPIS albo BRAK."],"31":["Podaj PORT|PRZYROST_CRC dla portu z największym przyrostem.","Zapisz WYSŁANE|ODEBRANE|UTRACONE z próby odbiornika.","Złóż protokół URZĄDZENIE|PORT|DECYZJA. Wpisz ODBIERZ albo WSTRZYMAJ."],"32":["Podaj PROFIL_AKTYWNY|PROFIL_DO_WDROŻENIA.","Przekaż NADANE|POTWIERDZONE_W_ARCH|BRAKUJĄCE.","Podaj URZĄDZENIE|PROFIL_DO_WDROŻENIA|DECYZJA. Wpisz ZATWIERDZ albo COFNIJ."],"29":["Który obraz spełnia wszystkie warunki instalacji? Podaj ID obrazu.","Podaj PROFIL|TUNEL dla ruchu do centrali.","Przekaż protokół BRAMA|OBRAZ|PREFIKS."],"30":["Gdzie zamontowano urządzenie? Podaj SZAFA|POZYCJA.","Oceń pierwszy pomiar. Podaj STAN_ŁĄCZA|LICZBA_UTRACONYCH|DECYZJA. Po zatwierdzeniu otrzymasz pomiar kontrolny.","Na podstawie pomiaru kontrolnego wpisz CHG-ID|SERIAL|DECYZJA|LICZBA_UTRACONYCH."],"23":["Przepisz dane jako 16 bitów bez spacji, najpierw bajt A, potem B.","Podaj wartości dziesiętne bajtów A i B jako A|B.","Przekaż raport ID_RAMKI|DWIE_LITERY_ASCII|VALID lub HOLD (ostatnie pole to wynik kontroli XOR)."],"24":["Podaj liczbowy próg dający najwięcej trafień w budżecie dyżuru.","Dla wybranego progu podaj TP|FP|FN.","Przekaż ID_PRÓBY|PRÓG|POZOSTAŁY_BUDŻET_FP|DECYZJA. Wybierz PILOT lub HOLD."],"25":["Podaj dwa ID meldunków produkcyjnych chronologicznie, oddzielone przecinkiem.","Podaj ZASÓB|MINUTY_DO_IZOLACJI|STATUS. Użyj CONTAINED lub RESTORED.","Przekaż ZASÓB|ZESPÓŁ|NASTĘPNA_CZYNNOŚĆ zgodnie z procedurą zmiany."],"26":["Która szafa zasila obydwa tory produkcyjne? Podaj jej ID.","Podaj identyfikatory przełączników w kolejności tor A|tor B.","Zapisz TOR_DO_PRZENIESIENIA|DOCELOWA_SZAFA|ROZDZIEL."],"27":["Podaj trzy stany kolejki po obsłudze kolejnych okien jako Q1|Q2|Q3 (MiB).","Podaj numer okna szczytu i jego rozmiar jako OKNO|SZCZYT_MiB.","Zapisz MINIMUM_Z_REZERWĄ|MODUŁ_MiB|ZAPAS_NAD_MINIMUM."],"28":["Podaj ID jedynego projektu z dokładnie dozwolonym zestawem pól i właściwym odbiorcą.","Podaj ID nadmiarowego projektu dla właściwego odbiorcy oraz dodatkowe pole jako ID|POLE.","Podaj ID_ZATWIERDZONEGO_PROJEKTU|ODBIORCA|RELEASE."]},view(m,files){if(m>=44&&m<=67)return consoleWorkbench(m);if(m===43)return pulseWorkbench(files);if(m===41||m===42)return replayLab(m,files);if(m===39||m===40)return fieldWorkbench(m,files);if(m===37||m===38)return simulationWorkbench(m,files);if(m>=29&&m<=36)return networkWorkbench(files);return m<=25?finaleWorkbench(m,files):shadowWorkbench(m,files)}};
})();