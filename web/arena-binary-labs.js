(()=>{'use strict';
const cases=[
  {
    "title": "BIN-01 · Awaria dekodera obrazu",
    "brief": "Dyżurny otrzymał zgłoszenie awarii po aktualizacji dekodera. Ustal klasę błędu i wybierz test regresji.",
    "artifact": "Raport diagnostyczny D-17\nModuł: decode_scanline\nOperacja: odczyt poza przydzielonym obszarem\nOczekiwana długość wiersza: 512 B\nDostępne dane wiersza: 480 B\nIntegralność nagłówka: poprawna",
    "questions": [
      [
        "Wybierz zapis, który pozwala odróżnić uszkodzony wiersz od poprawnej ramki.",
        "A · nagłówek OK, wiersz 512 B z 512 B",
        "B · nagłówek OK, wiersz 480 B z 512 B",
        "C · brak danych o długości wiersza"
      ],
      [
        "Który warunek parser pominął?",
        "Zgodność długości wiersza z dostępnymi danymi",
        "Zgodność identyfikatora wersji",
        "Zgodność sumy kontrolnej nagłówka"
      ],
      [
        "Który test potwierdzi naprawę?",
        "Dekodowanie wyłącznie pustego obrazu",
        "Odrzucenie skróconego wiersza i poprawne przyjęcie kompletnego",
        "Porównanie czasu startu procesu"
      ]
    ],
    "answers": [
      1,
      0,
      1
    ],
    "review": "Kontrola musi poprzedzać odczyt wiersza. Para przypadków granicznych sprawdza zarówno odrzucenie brakujących danych, jak i obsługę prawidłowej ramki.",
    "level": 3,
    "tool": "Porównanie ramek",
    "hint": "Zestaw liczbę dostępnych bajtów z długością deklarowaną przez dekoder.",
    "doc": "Raport odbioru D-17",
    "result": "Próba A: dekodowanie kompletnej ramki zakończone. Próba B: skrócona ramka odrzucona przed odczytem."
  },
  {
    "title": "BIN-02 · Bramka wydania ELF",
    "brief": "Podejmij decyzję o wydaniu nowej wersji usługi na podstawie metadanych kompilacji i zatwierdzonej polityki.",
    "artifact": "Polityka wydania: PIE, niewykonywalny stos, pełne RELRO\nTyp pliku: PIE executable\nGNU_STACK: RW\nGNU_RELRO: obecny\nBIND_NOW: brak\nWiązanie symboli: lazy",
    "questions": [
      [
        "Wybierz parę pól potrzebną do oceny ochrony tablicy relokacji.",
        "Typ ELF i architektura",
        "GNU_STACK i rozmiar pliku",
        "GNU_RELRO i tryb wiązania symboli"
      ],
      [
        "Który wymóg pozostaje niespełniony?",
        "Niewykonywalny stos",
        "Pełne RELRO",
        "PIE"
      ],
      [
        "Który dowód pozwoli zamknąć zgłoszenie?",
        "Podpisanie dotychczasowego artefaktu",
        "Zmiana nazwy wersji",
        "Kontrola GNU_RELRO i natychmiastowego wiązania w ponownie zbudowanym pliku"
      ]
    ],
    "answers": [
      2,
      1,
      2
    ],
    "review": "Segment GNU_RELRO i odroczone wiązanie oznaczają częściowe RELRO. Po przebudowie zespół wydaniowy powinien powtórzyć kontrolę na dokładnie tym pliku, który trafi do dystrybucji.",
    "level": 5,
    "tool": "Inspekcja artefaktu wydania",
    "hint": "Decyzja o wydaniu wymaga porównania segmentu RELRO i chwili rozwiązywania symboli.",
    "doc": "Protokół wydania RC2",
    "result": "Kontrola RC2: PIE executable, GNU_STACK RW, GNU_RELRO obecny, BIND_NOW aktywne."
  },
  {
    "title": "BIN-03 · Cykl życia dekodera",
    "brief": "Przeanalizuj zapis zdarzeń z testu anulowania zadania. Wskaż naruszoną regułę własności i kryterium odbioru poprawki.",
    "artifact": "14:21:05.001  Utworzono obiekt D42\n14:21:05.003  Dodano callback dla D42 do kolejki\n14:21:05.009  Anulowano zadanie i zwolniono D42\n14:21:05.012  Callback odczytuje D42\nDiagnostyka: odczyt po zakończeniu życia obiektu",
    "questions": [
      [
        "Która para zdarzeń potwierdza naruszenie czasu życia D42?",
        "Zwolnienie 14:21:05.009 i odczyt 14:21:05.012",
        "Utworzenie i rejestracja callbacku",
        "Rejestracja callbacku i anulowanie zadania"
      ],
      [
        "Co wyjaśnia awarię?",
        "Błędna kolejność bajtów",
        "Brak symboli debugowania",
        "Callback zachował dostęp do zwolnionego obiektu"
      ],
      [
        "Który test najlepiej weryfikuje poprawkę?",
        "Kontrolowane przeploty anulowania i callbacku z weryfikacją życia obiektu",
        "Test wydajności bez anulowania",
        "Ponowne podpisanie binarium"
      ]
    ],
    "answers": [
      0,
      2,
      0
    ],
    "review": "Zakończenie zadania musi uwzględniać oczekujące wywołania. Test powinien objąć anulowanie zarówno przed rozpoczęciem callbacku, jak i podczas jego pracy.",
    "level": 7,
    "tool": "Rekonstrukcja osi czasu",
    "hint": "Porównaj moment ostatniego dostępu z momentem zwolnienia tego samego identyfikatora.",
    "doc": "Protokół testu anulowania",
    "result": "Wariant A: anulowanie usuwa oczekujące wywołanie przed zwolnieniem. Wariant B: uruchomiony callback kończy pracę przed zwolnieniem."
  }
];
const stages=['Analiza dowodów','Diagnoza','Weryfikacja poprawki'];
function node(tag,text){const n=document.createElement(tag);if(text)n.textContent=text;return n}
function button(text,click){const b=node('button',text);b.type='button';b.onclick=click;return b}
function mount(root){
 const dialog=node('dialog');dialog.className='binary-dialog';dialog.setAttribute('aria-labelledby','binary-title');document.body.append(dialog);
 const grid=node('div');grid.className='binary-grid';root.append(grid);
 cases.forEach((c,index)=>{
 const key='genesis.binary.v2.'+index;let step=0;
 try{const saved=Number(sessionStorage.getItem(key));if(Number.isInteger(saved)&&saved>=0&&saved<=3)step=saved}catch{}
 let completed=step===3;try{completed=completed||sessionStorage.getItem(key+'.done')==='1'}catch{}
 const card=button('',open),status=node('small');const img=node('img');img.className='arena-cover';img.alt='';img.loading='lazy';img.src='./assets/cyber-war/first-signal/op-'+['003','008','006'][index]+'.webp';card.append(img);card.append(node('span',c.title.split(' · ')[0]+'   /   Trudność '+c.level+'/10'),node('strong',c.title.split(' · ')[1]),node('p',c.brief),status);grid.append(card);
 function update(){card.dataset.complete=String(completed);card.dataset.step=String(step);status.textContent=step===3?'Ukończono · Otwórz omówienie':step?'Kontynuuj · '+step+'/3 etapów':'Rozpocznij laboratorium'}
 function save(){completed=completed||step===3;try{sessionStorage.setItem(key,String(step));if(completed)sessionStorage.setItem(key+'.done','1')}catch{}update();document.dispatchEvent(new Event('binary-progress'))}
 function open(){render();dialog.showModal()}
 function render(){
 dialog.replaceChildren();const title=node('h2',c.title);title.id='binary-title';const close=button('×',()=>dialog.close());close.className='binary-close';close.setAttribute('aria-label','Zamknij laboratorium');
 dialog.append(close,title,node('small','Trudność '+c.level+'/10 · ukończone etapy '+step+'/3'),node('h3','Odprawa'),node('p',c.brief),node('h3',c.tool),node('pre',c.artifact));
 if(step===3){dialog.append(node('h3','Omówienie'),node('p',c.review),node('h3',c.doc),node('p',c.result),button('Powtórz laboratorium',()=>{step=0;save();render()}),button('Wróć do wyboru misji',()=>dialog.close()));return}
 const [q,...options]=c.questions[step];const group=node('fieldset');group.append(node('legend',q));options.forEach((opt,i)=>{const label=node('label'),input=node('input');input.type='radio';input.name='binary-answer';input.value=i;label.append(input,document.createTextNode(opt));group.append(label)});
 const heading=node('h3','Etap '+(step+1)+' · '+stages[step]);heading.tabIndex=-1;const hint=node('details');hint.append(node('summary','Podpowiedź'),node('p',c.hint));const msg=node('p');msg.setAttribute('role','status');
 dialog.append(heading,group,hint,button('Sprawdź decyzję',()=>{const v=group.querySelector(':checked');if(!v||Number(v.value)!==c.answers[step]){msg.textContent=v?'Wróć do raportu i porównaj wybraną odpowiedź z dowodami.':'Wybierz odpowiedź.';return}step++;save();render();const next=dialog.querySelector('[tabindex]')||dialog.querySelector('button');next.focus()}),msg)
 }
 update();
 });
}
document.querySelectorAll('[data-binary-labs]').forEach(mount);document.dispatchEvent(new Event('binary-progress'));
})();