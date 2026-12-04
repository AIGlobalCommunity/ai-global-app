'use strict';
const categories = [
['Cryptography','CR','manifest podpisów|archiwum certyfikatów|koperta szyfrowa|dziennik rotacji kluczy|zegar urzędu znaczników czasu|zestaw sum kontrolnych|mapa zaufania|rejestr unieważnień|repozytorium kluczy publicznych|protokół odzyskania kopii'],
['Web Security','WEB','polityka sesji|formularz zgody|konfiguracja nagłówków|dziennik logowania|reguły pamięci podręcznej|kontrakt API|profil ciasteczek|macierz dostępu do dokumentów|raport zależności|rejestr wylogowań'],
['Digital Forensics','DF','obraz karty pamięci|historia przeglądarki|metadane zdjęć|kopia poczty|dziennik systemowy|transkrypcja rozmowy|manifest dowodowy|oś czasu telefonu|archiwum kopii przyrostowych|rejestr podłączeń USB'],
['Blue Team','BT','kolejka alertów|dziennik EDR|reguła korelacji|raport izolacji hosta|harmonogram dyżurów|rejestr wyjątków|bilans telemetrii|meldunek incydentu|protokół eskalacji|historia aktualizacji sensora'],
['Network Security','NET','mapa VLAN|zapis DHCP|dziennik DNS|trasa awaryjna|konfiguracja portu lustrzanego|macierz zapory|seria pomiarów opóźnień|raport utraty pakietów|inwentaryzacja przełączników|plan adresacji'],
['Reverse Engineering','REV','nagłówek ELF|tablica symboli|graf stanów parsera|mapa sekcji|zapis wywołań|tablica zasobów|historia kompilacji|format komunikatu|zestaw stałych|listing walidatora'],
['OSINT','OS','archiwum komunikatów|katalog domen testowych|mapa miejsc fikcyjnych|biuletyn organizacji|chronologia publikacji|rejestr korekt|zestaw zdjęć treningowych|karta źródła|bibliografia raportu|mapa zależności instytucji'],
['Steganography','ST','obraz paletowy|kanał alfa|widmo nagrania|sekwencja klatek|margines dokumentu|plan warstw grafiki|metadane miniatury|ścieżka napisów|układ odstępów|zapis impulsów świetlnych'],
['AI Security','AI','karta modelu|zbiór walidacyjny|dziennik moderacji|raport dryfu|metryki klasyfikatora|manifest danych|ocena halucynacji|raport anonimizacji|historia wersji modelu|rejestr nadzoru człowieka'],
['Linux Security','LIN','polityka sudo|jednostka systemd|harmonogram kopii|uprawnienia katalogu|dziennik PAM|manifest pakietów|profil AppArmor|konfiguracja montowania|reguła audytu|historia kont usługowych'],
['Binary Exploitation (Pwn)','BIN','raport sanitizera|zrzut po awarii|test graniczny dekodera|kontrakt długości bufora|mapa własności pamięci|profil zabezpieczeń kompilacji|historia alokacji|raport testów regresji|dziennik obsługi błędów|specyfikacja indeksowania'],
['Cloud & Container Security','CLD','manifest obrazu|polityka IAM|szablon wdrożenia|reguła retencji obiektów|dziennik klastra|lista sekretów testowych|profil izolacji kontenera|plan kopii regionu|rejestr zmian infrastruktury|polityka ruchu między usługami'],
['Malware Analysis','MAL','raport piaskownicy|inwentarz procesów|zestaw skrótów próbek|historia zmian plików|dziennik kwarantanny|raport reputacji|oś czasu obserwacji|zestaw etykiet rodzin|profil zachowania|wynik powtórki analizy'],
['Miscellaneous','MIX','harmonogram ćwiczenia|mapa zależności usług|zestaw kodów ratunkowych|protokół przekazania dyżuru|raport dostępności|lista właścicieli ryzyka|dziennik kryzysowy|plan odtworzenia|rejestr zgłoszeń|macierz priorytetów']
];
const challenges = [
// Title, participant deliverable, division of evidence in multiplayer.
['Brakujący fragment','Wskaż lukę w materiale i wybierz niezależny dowód potrzebny do jej uzupełnienia.','Jedna osoba dostaje materiał z luką, druga indeks kopii. Uzgodnijcie brakujący wpis i źródło potwierdzenia.'],
['Sprzeczne wersje','Porównaj dwie wersje i wskaż zmianę wpływającą na decyzję operatora.','Rozdzielcie wersje między analityków i złóżcie wspólny wykaz różnic z oceną skutku.'],
['Fałszywy alarm','Oddziel prawidłowy wyjątek od anomalii. Wskaż zapis uzasadniający odrzucenie alarmu.','Zespół ocenia alarm na podstawie obserwacji i osobno wydanego rejestru wyjątków.'],
['Próba odbiorowa','Zaprojektuj próbę dodatnią i ujemną, następnie wydaj decyzję odbiorową na podstawie wyników.','Projektant zapisuje kryterium przed odsłonięciem wyniku operatorowi. Audytor zatwierdza decyzję.'],
['Przesunięty zegar','Skoryguj przesunięcie czasu między źródłami i wskaż kolejność trzech zdarzeń.','Porównajcie zegary dwóch stanowisk. Przekażcie wspólną chronologię i punkt synchronizacji.'],
['Minimalny zakres','Wybierz najmniejszy zestaw danych wystarczający do niezależnego rozstrzygnięcia sprawy.','Analityk dobiera dowody, recenzent próbuje odtworzyć wynik wyłącznie z przekazanego pakietu.'],
['Przerwana ciągłość','Znajdź ostatni potwierdzony stan i określ, od którego momentu potrzebna jest ponowna weryfikacja.','Rozdzielcie okres przed i po przerwie. Ustalcie granicę zaufania i warunek wznowienia.'],
['Ukryty duplikat','Wykryj dwa zapisy tej samej obserwacji i przelicz wynik po usunięciu duplikatu.','Każda osoba analizuje osobny eksport. Wspólnie uzgodnijcie klucz dopasowania i poprawiony wynik.'],
['Ograniczony budżet','Wybierz dwa z pięciu pomiarów, które rozróżnią konkurencyjne hipotezy. Uzasadnij drugi wybór wynikiem pierwszego.','Kapitan rozdziela dwa pomiary między stanowiska. Po pierwszym wyniku drużyna wybiera drugi i zamyka hipotezę.'],
['Niezależna powtórka','Odtwórz decyzję na nowej próbce i wskaż warunek, przy którym trzeba ją zmienić.','Pierwsza para zapisuje decyzję, druga dostaje nową próbkę. Porównajcie rezultat i opiszcie rozbieżność.']
];
const published={
 'CR-017':['Próba odtworzenia','Odzyskaj blok z parzystości i sprawdź, czy kolejna awaria pozwoli na odczyt.','Analityk odbudowuje blok, recenzent niezależnie wyznacza trasę odzyskiwania.'],
 'CR-018':['Dowód w drzewie','Złóż dowód Merkle’a i skonfrontuj obliczony korzeń z niezależnym biuletynem.','Analityk składa dowód, recenzent sprawdza jego korzeń i podpis biuletynu.'],
 'CR-015':['Przesunięty zegar','Uzgodnij przedział z trzech podpisanych poświadczeń i wydaj werdykt względem terminu.','Analityk kalibruje niezależnych świadków, recenzent rozstrzyga spór po odkryciu terminu.'],
 'CR-016':['Minimalny zakres','Zbuduj najtańszy pakiet unieważnienia bez wyłączania zdrowych usług.','Analityk buduje plan, recenzent po kontroli zmienia go albo wstrzymuje operację.']
};
const $=id=>document.getElementById(id);
const catalog=categories.flatMap(([category,prefix,materials])=>{
  $('cat').append(new Option(category+' · 100',category));
  return materials.split('|').flatMap((material,i)=>challenges.map(([title,single,multi],j)=>({
    category,id:prefix+'-'+String(10*i+j+1).padStart(3,'0'),title:title+' · '+material,single,multi
  })));
});
for(const r of catalog)if(published[r.id])[r.title,r.single,r.multi]=published[r.id];
let index=0;
const fold=s=>s.toLocaleLowerCase('pl').normalize('NFD').replace(/[\u0300-\u036f]/g,'').replace(/ł/g,'l');
function draw(){
 const view=$('mode').value,words=fold($('query').value).split(/\s+/).filter(Boolean);
 const rows=catalog.filter(r=>(!$('cat').value||$('cat').value===r.category)&&words.every(w=>fold([r.id,r.category,r.title,view==='Multiplayer'?'':r.single,view==='Single'?'':r.multi].join(' ')).includes(w)));
 const pages=Math.ceil(rows.length/20);
 $('cards').replaceChildren();$('count').textContent=rows.length?'Pomysły: '+rows.length:'Brak pasujących pomysłów.';
 for(const r of rows.slice(index*20,index*20+20)){
  const card=document.createElement('article');
  for(const [tag,value] of [['strong',r.id+' · '+r.category+(['CR-001','CR-002','CR-003','CR-004','CR-005','CR-006','CR-007','CR-008','CR-009','CR-010','CR-011','CR-012','CR-013','CR-014','CR-015','CR-016','CR-017','CR-018'].includes(r.id)?' · Wdrożona':'')],['h2',r.title],['p',view==='Multiplayer'?'':'Single · '+r.single],['p',view==='Single'?'':'Multiplayer · '+r.multi]]){
   if(value){const n=document.createElement(tag);n.textContent=value;card.append(n)}
  }$('cards').append(card)
 }
 $('page').textContent=pages?'Strona '+(index+1)+' z '+pages:'';$('prev').disabled=index===0;$('next').disabled=index+1>=pages;
}
$('filters').oninput=()=>{index=0;draw()};$('filters').onsubmit=e=>e.preventDefault();$('filters').onreset=()=>{index=0;setTimeout(draw,0)};
$('prev').onclick=()=>{index--;draw();$('count').scrollIntoView()};$('next').onclick=()=>{index++;draw();$('count').scrollIntoView()};draw();
