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
window.genesisCaseWorkbench={networkCommands,questions:{"35": ["Podaj HOST|SEKUNDA_UTC|UNIKALNE_BAJTY_DO_ARCH.", "Podaj ID obrazów dla właściwej migawki: WYBRANY|ODRZUCONY_ZA_SIEĆ|ODRZUCONY_ZA_DYSK.", "Podaj BRAKUJĄCE_SEKUNDY|DECYZJA. Wpisz ZAMKNIJ lub UZUPELNIJ."], "36": ["Podaj trzy ID zatwierdzonego łańcucha: SYMPTOM|DECYZJA|WERYFIKACJA.", "Podaj stare i nowe cele aliasów: STARA_DECYZJA|NOWA_DECYZJA|STARY_TEST|NOWY_TEST.", "Podaj NAJSŁABSZA_GRUPA|PROCENT|LICZEBNOŚĆ|DECYZJA. Wpisz PUBLIKUJ lub WSTRZYMAJ."],"33": ["Podaj BSSID|KANAŁ nadajnika spoza ewidencji podszywającego się pod sieć służbową.", "Z raportu kontrolera podaj PRÓBY|UDANE.", "Podaj BSSID|OCENA. Wpisz POTWIERDZONE, jeśli doszło do połączenia, lub BRAK."], "34": ["Podaj ZAPIS|INTERFEJS dla alertu z godziny 10:15.", "Podaj identyfikator sesji oraz sumę bajtów jej ramek: SESJA|BAJTY.", "Podaj SESJA|ZAPISANE_BAJTY|OCENA. Wpisz ZAPIS albo BRAK."],"31":["Podaj PORT|PRZYROST_CRC dla portu z największym przyrostem.","Zapisz WYSŁANE|ODEBRANE|UTRACONE z próby odbiornika.","Złóż protokół URZĄDZENIE|PORT|DECYZJA. Wpisz ODBIERZ albo WSTRZYMAJ."],"32":["Podaj PROFIL_AKTYWNY|PROFIL_DO_WDROŻENIA.","Przekaż NADANE|POTWIERDZONE_W_ARCH|BRAKUJĄCE.","Podaj URZĄDZENIE|PROFIL_DO_WDROŻENIA|DECYZJA. Wpisz ZATWIERDZ albo COFNIJ."],"29":["Który obraz spełnia wszystkie warunki instalacji? Podaj ID obrazu.","Podaj PROFIL|TUNEL dla ruchu do centrali.","Przekaż protokół BRAMA|OBRAZ|PREFIKS."],"30":["Gdzie zamontowano urządzenie? Podaj SZAFA|POZYCJA.","Oceń pierwszy pomiar. Podaj STAN_ŁĄCZA|LICZBA_UTRACONYCH|DECYZJA. Po zatwierdzeniu otrzymasz pomiar kontrolny.","Na podstawie pomiaru kontrolnego wpisz CHG-ID|SERIAL|DECYZJA|LICZBA_UTRACONYCH."],"23":["Przepisz dane jako 16 bitów bez spacji, najpierw bajt A, potem B.","Podaj wartości dziesiętne bajtów A i B jako A|B.","Przekaż raport ID_RAMKI|DWIE_LITERY_ASCII|VALID lub HOLD (ostatnie pole to wynik kontroli XOR)."],"24":["Podaj liczbowy próg dający najwięcej trafień w budżecie dyżuru.","Dla wybranego progu podaj TP|FP|FN.","Przekaż ID_PRÓBY|PRÓG|POZOSTAŁY_BUDŻET_FP|DECYZJA. Wybierz PILOT lub HOLD."],"25":["Podaj dwa ID meldunków produkcyjnych chronologicznie, oddzielone przecinkiem.","Podaj ZASÓB|MINUTY_DO_IZOLACJI|STATUS. Użyj CONTAINED lub RESTORED.","Przekaż ZASÓB|ZESPÓŁ|NASTĘPNA_CZYNNOŚĆ zgodnie z procedurą zmiany."],"26":["Która szafa zasila obydwa tory produkcyjne? Podaj jej ID.","Podaj identyfikatory przełączników w kolejności tor A|tor B.","Zapisz TOR_DO_PRZENIESIENIA|DOCELOWA_SZAFA|ROZDZIEL."],"27":["Podaj trzy stany kolejki po obsłudze kolejnych okien jako Q1|Q2|Q3 (MiB).","Podaj numer okna szczytu i jego rozmiar jako OKNO|SZCZYT_MiB.","Zapisz MINIMUM_Z_REZERWĄ|MODUŁ_MiB|ZAPAS_NAD_MINIMUM."],"28":["Podaj ID jedynego projektu z dokładnie dozwolonym zestawem pól i właściwym odbiorcą.","Podaj ID nadmiarowego projektu dla właściwego odbiorcy oraz dodatkowe pole jako ID|POLE.","Podaj ID_ZATWIERDZONEGO_PROJEKTU|ODBIORCA|RELEASE."]},view(m,files){if(m>=29&&m<=36)return networkWorkbench(files);return m<=25?finaleWorkbench(m,files):shadowWorkbench(m,files)}};
})();