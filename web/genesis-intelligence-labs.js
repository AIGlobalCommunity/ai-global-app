/* Read-only instruments for the full training console. All sources are case files. */
(() => {
  const csv = (read, path, header) => {
    const [columns, ...lines] = read(path).trim().split(/\r?\n/);
    if (columns !== header) throw Error('Sprawdź kolejność plików i nazwy kolumn: ' + header);
    return lines.map(line => line.split(','));
  };
  const tools = {
    lineage(read, args) {
      const reports = csv(read,args[0],'report,sector,origin,verified,age_h');
      const origins = new Map(csv(read,args[1],'origin,lineage'));
      const bySector = new Map();
      for (const [,sector,source,verified,age] of reports) {
        if (verified !== 'YES' || Number(age)>24) continue;
        if (!bySector.has(sector)) bySector.set(sector,new Set());
        if (!origins.has(source)) throw Error('Brak źródła w rejestrze: '+source);
        bySector.get(sector).add(origins.get(source));
      }
      return [...bySector].map(([sector,families])=>[sector,families.size,[...families].join(', ')]);
    },
    contrast(read,args) {
      const models = csv(read,args[0],'hypothesis,signal,expected');
      const observed = csv(read,args[1],'signal,observed,quality').filter(row=>row[2]==='SIGNED');
      const results = new Map();
      for (const [model,signal,value] of models) {
        if (!results.has(model)) results.set(model,[]);
        if (observed.some(row=>row[0]===signal && row[1]!==value)) results.get(model).push(signal);
      }
      return [...results].map(([model,conflicts])=>[model,conflicts.length,conflicts.join(', ') || 'brak sprzeczności']);
    },
    incidence(read,args) {
      const rows = csv(read,args[0],'sector,window,alerts,requests,quality');
      const totals = new Map();
      for (const [sector,window,alerts,requests,quality] of rows) {
        if (quality !== 'VALID') continue;
        const key=sector+' / '+window;
        const sum=totals.get(key)||[0,0];
        sum[0]+=Number(alerts);
        sum[1]+=Number(requests);
        totals.set(key,sum);
      }
      return [...totals].map(([key,[alerts,requests]])=>[key,1000*alerts/requests,alerts+' alarmów / '+requests+' żądań']);
    }
  };
  const config = {
    lineage:[59,2,'Niezależne rodziny źródeł'],
    contrast:[60,2,'Sprzeczności z podpisanym pomiarem'],
    incidence:[61,1,'Alarmy na tysiąc żądań']
  };
  const notebooks = {
    59: [
      ['Biurko redaktora', 'Dwie redakcje mogą cytować tego samego obserwatora. Wybierz sektor z wieloma meldunkami i ręcznie odtwórz drogę jednego z nich od report przez origin do lineage. Porównaj liczbę publikacji z liczbą rodzin zwróconą przez lineage.'],
      ['Odwołanie od alarmu', 'Znajdź korektę o nieważnym podpisie oraz ważną korektę dotyczącą innego sektora. Wyjaśnij, dlaczego żadna nie zmienia Twojej oceny. Następnie ustal, które przedruki tracą moc po właściwym wycofaniu.'],
      ['Meldunek na zmianę', 'Wskaż źródło rozstrzygające o utrzymaniu lub zmianie poziomu alarmu. W dwóch zdaniach przekaż następcy, co wiadomo oraz jaka nowa informacja zmieniłaby decyzję.']
    ],
    60: [
      ['Spór przy konsoli', 'Zespół integracji podejrzewa synchronizację (SYNC), operator ręczny transfer (MANUAL), a SOC rozważa ponowne przetworzenie zapisu (REPLAY) lub pracę usługi (SERVICE). Jedynka oznacza obecność cechy, zero jej brak. Zapisz swój pierwszy typ, zanim obejrzysz raport contrast.'],
      ['Projekt próby', 'Rozpisz przewidywania obu finalistek dla każdego dostępnego pomiaru. Wskaż tani test, który niczego nie rozstrzyga, i droższy test rozstrzygający. Wyjaśnij, dlaczego wybrana próba ma większą wartość niż potwierdzenie pierwszej intuicji.'],
      ['Przegląd kontrdowodu', 'Porównaj podpisany wynik z wcześniejszą pogłoską o tym samym sygnale. Wskaż, jaki pojedynczy wynik odwróciłby rozstrzygnięcie, oraz które elementy raportu nadal opierają się tylko na relacji operatora.']
    ],
    61: [
      ['Odprawa dyżuru', 'Najpierw porównaj surowe liczby alarmów, potem ruch. Ręcznie sprawdź jeden wskaźnik z incidence i wyjaśnij, dlaczego średnia wskaźników z nierównych okien może prowadzić do innego wyniku niż iloraz sum.'],
      ['Selekcja alarmów', 'Uzgodnij całkowitą liczbę alarmów w próbce sektora z trzema grupami: potwierdzone, ćwiczebne i duplikaty. Ustal, czy omyłkowe doliczenie symulacji zmieniłoby decyzję przy podanym progu.'],
      ['Decyzja o zamknięciu', 'Oblicz pokrycie najsłabszego kanału i porównaj je z pokryciem całkowitym. Przygotuj krótką rekomendację dla następnej zmiany wraz z konkretnym warunkiem ponownej oceny.']
    ]
  };
  window.genesisIntelNotebook = mission => {
    const section = document.createElement('section');
    const heading = document.createElement('h4');
    heading.textContent = 'Karta pracy analityka';
    section.append(heading);
    for (const [index,[title,text]] of notebooks[mission].entries()) {
      const row = document.createElement('details');
      const toggle = document.createElement('summary');
      toggle.textContent = (index+1)+'. '+title;
      const instruction = document.createElement('p');
      instruction.textContent = text;
      row.append(toggle,instruction);
      section.append(row);
    }
    return section;
  };
  window.genesisIntelCommand = (command,mission,args,read,out) => {
    const [required,count,label]=config[command];
    if (mission!==required || args.length!==count) throw Error('Sprawdź składnię w instrukcji stanowiska OP'+required);
    const rows=tools[command](read,args);
    out(label+'\n'+rows.map(row=>row.join(' | ')).join('\n'));
    document.dispatchEvent(new CustomEvent('genesis:console-lab',{detail:{mission,label,metrics:rows.map(([name,value])=>[name,value]),intelRows:rows}}));
  };
})();
