(() => {
 'use strict';
 // Training difficulty is editorial metadata only. It never sets rewards or penalties.
 // Index = operation number (0 is unused). Add a reviewed level when releasing a mission.
 const levels = Object.freeze([null,4,6,7,8,7,8,7,8,8,8,8,9,7,8,7,8,7,8,8,7,8,9,7,8,9,7,8,8,7,8,7,8,7,8,7,7,5,6,5,6,6,6,6,7,8,8,8,8,7,8,8,8,8,8,9,8,8,8,8,8,8,8,7,9,9,9,7,8,9,8,9,8,9,8,8,8,8,9,8,8,8,9,9,9,9,8,9,9,9,9,9,9,9,9,9,9]);
 const reasons = Object.freeze({
  "85":"Graf przyczynowy, sygnatury i granice przypisania tożsamości.",
  "86":"Rozpoznanie systemów, nagłówki HEX i klasyfikacja luk.",
  "88":"Wybór portfela dowodów w budżecie, analiza bitowa i granice obrazu.",
  "89":"Falsyfikacja hipotez, odzyskanie brakującego bajtu i niezależna weryfikacja.",
  "91":"Plan miejsca, kolejność zabezpieczenia, stan ulotny i ciągłość dowodowa.",
  "92":"Drzewo kwalifikacji, macierz ryzyka, zmiana faktów i raport po incydencie.",
  "94":"Kalibracja reguł złożonych, ślepa próba, granice materiału i integralność.",
  "95":"Kanały obserwacji, odtwarzanie zdarzeń i porównanie eksperymentu kontrolnego.",
  "96":"Topologia przepływów, próg anomalii, potwierdzenie odbiorcy i plan dochodzenia.",
  "93":"Stanowisko obrazowania, rozpoznanie nośników, niezależna próba i odczyt zakresu.",
  "90":"Plan bezkolizyjny, zmiana zgody, minimalizacja i odbiór koordynacyjny.",
  "87":"Konfiguracja zestawu, skróty, ścieżka krytyczna i niezależny odbiór.",
  "82":"Przedziały niepewności, korelacja przepływów i niezależne sprostowanie.",
  "83":"Mandat, izolacja, optymalizacja par i kontrola pokwitowania.",
  "84":"Selekcja narzędzia, rekonstrukcja bajtów, SHA-256 i wybór niezależnych magazynów.",
  "62": "Dobór minimalnego zestawu dowodów pod ograniczenia ujawnienia i ponowna ocena po korekcie.",
  "63": "Weryfikacja jawnych progów umowy na próbkach szczytowych i po ponownej próbie.",
  "64": "Rozpoznanie paradoksu agregacji, porównanie przy stałych wagach i korekta mianownika.",
  "65": "Połączenie bramek i kosztów ofert z doborem kontroli i oceną dowodów odbiorowych.",
  "66": "Wyprowadzenie RTO i RPO z BIA, wyznaczenie ścieżki krytycznej i ocena prób odtworzenia.",
  "67": "Rekonstrukcja osi czasu, odróżnienie obserwacji od wpływu i aktualizacja raportu.",
  "68": "Dobór wykonalnej kolejności modułów z zależnościami i ocena ważności dowodów kwalifikacyjnych.",
  "69": "Uzgodnienie zegarów i granic dzierżawy, sprawdzenie podpisów i odróżnienie sesji od osoby.",
  "70": "Porównanie par pytań dla czterech hipotez w limicie czasu i kosztu oraz ocena brakującego sygnału.",
  "71": "Ustalenie wartości informacji przed różnymi terminami i dobór niezależnych źródeł do decyzji.",
  "72": "Powiązanie alarmów z oknami prac, rozpoznanie zależnych źródeł i korekta meldunku po protokole.",
  "76": "Cztery etapy: przyjęcie, przekazanie, integralność, uprawnione udostępnienie.",
  "77": "Cztery etapy: zakres, korelacja nagłówków, ekstrakcja, pakiet dowodowy.",
  "78": "Cztery etapy: obrazowanie, kontrola skrótów, niezależne przechowywanie i powtórka.",
  "74": "Korelacja wersji i aktualności podatności, optymalizacja okna napraw i niezależny odbiór.",
  "75": "Ocena ważności dowodów, deduplikacja niezależnych asesorów i rozstrzygnięcie powtórki.",
  "73": "Odtworzenie zmian stanu z kontraktu i śladu, projekt testów rozróżniających usterki oraz ocena poprawki."
});
 const levelFor = mission => {
  const id = Number(mission);
  return Number.isInteger(id) && Number.isInteger(levels[id]) && levels[id]>=1 && levels[id]<=10 ? levels[id] : null;
 };
 function render(node,mission,{category=false}={}) {
  const value = levelFor(mission);
  node.textContent = value === null ? 'TRUDNOŚĆ: NIEOCENIONA' : 'TRUDNOŚĆ '+value+'/10'+(category?' · '+(value>=7?'ZAAWANSOWANY':value>=5?'ŚREDNIOZAAWANSOWANY':'PODSTAWOWY'):'');
  if(value===null) delete node.dataset.level;
  else node.dataset.level=String(value);
  node.title=reasons[Number(mission)]||'';
  return value;
 }
 window.GenesisMissionDifficulty=Object.freeze({levelFor,render});
})();
