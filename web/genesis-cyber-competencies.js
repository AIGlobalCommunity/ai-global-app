(()=>{'use strict';
const roles={DF:['PD-WRL-002','Digital Forensics'],DE:['IN-WRL-002','Digital Evidence Analysis'],DC:['PD-WRL-001','Defensive Cybersecurity'],IR:['PD-WRL-003','Incident Response'],TA:['PD-WRL-006','Threat Analysis'],SS:['IO-WRL-006','Systems Security Analysis'],NO:['IO-WRL-004','Network Operations']};
const profiles={RISK:'Cybersecurity Risk Manager',ARCH:"Cybersecurity Architect",PRIV:"Cyber Legal, Policy & Compliance Officer",AUD:'Cybersecurity Auditor',DF:'Digital Forensics Investigator',IR:'Cyber Incident Responder',CTI:'Cyber Threat Intelligence Specialist',CI:'Cybersecurity Implementer'};
const catalog={
1:['Fractured Signal',['DF'],['DF'],['DE.AE'],['Interpretacja zapisu HEX','Analiza przechwyconego materiału']],
2:['Ghost Transmission',['DF'],['DF'],['DE.AE'],['Dekodowanie Base64','Weryfikacja integralności SHA-256']],
3:['Reverse Signal',['DF'],['DF'],['DE.AE'],['Ustalanie kolejności fragmentów','Rekonstrukcja tekstu']],
4:['Cipher Labyrinth',['DF'],['DF'],['DE.AE'],['Wielostopniowe transformacje danych','Weryfikacja rekonstruowanego materiału']],
5:['Silent Intruder',['DC','IR'],['IR'],['DE.AE','RS.AN'],['Filtrowanie alertów SOC','Korelacja zdarzeń','Rozpoznawanie incydentów']],
6:['Digital Evidence',['DF','DE'],['DF'],['RS.AN'],['Analiza metadanych','Weryfikacja sum kontrolnych','Ocena pochodzenia dowodów']],
7:['Network Anomaly',['DC','NO'],['IR'],['DE.CM','DE.AE'],['Analiza protokołów','Filtrowanie pakietów','Korelacja przepływów']],
8:['Configuration Audit',['SS'],['CI'],['PR.PS','PR.AA'],['Audyt konfiguracji Linux','Ocena uprawnień','Porównanie z polityką bezpieczeństwa']],
9:['Classified Report',['TA'],['CTI'],['DE.AE','RS.AN'],['Ocena wiarygodności źródeł','Analiza metadanych dokumentów','Rekonstrukcja chronologii']],
10:['Fragmented Signal',['DF','DE'],['DF'],['RS.AN'],['Analiza HEX i offsetów','Weryfikacja integralności','Rekonstrukcja bloków']],
11:['Phantom Identity',['DC','IR'],['IR','CI'],['PR.AA','DE.AE','RS.AN'],['Korelacja zdarzeń IAM','Analiza MFA i zmian ról','Reakcja na naruszenie tożsamości']],
13:['Broken Custody',['DF'],['DF'],['RS.AN'],['Łańcuch dowodowy','Integralność materiału']],
15:['Privilege Drift',['SS'],['IR'],['PR.AA'],['Przegląd uprawnień i wyjątków']],
20:['Silent Sensor',['DC'],['IR'],['DE.CM'],['Ocena ciągłości telemetrii']],
21:['Orphan Grant',['SS'],['IR'],['PR.AA'],['Weryfikacja dostępu usług']],
26:['Common Ground',['SS'],['ARCH'],['PR.IR'],['Zasilanie niezależnych torów OT']],
27:['Buffer Tide',['NO'],['CI'],['PR.IR'],['Pojemność bufora telemetrii']],
29:['Voice Gateway',['NO'],['CI'],['PR.PS'],['Dobór obrazu bramy VoIP i profilu VPN']],
43:['Pulse Window',['DC'],['RES'],['DE.CM'],['Eksperyment i niezależna powtórka pomiarów']],44:['Sensor Academy',['DC'],['RES'],['DE.CM'],['Kalibracja sensorów i próba ślepa']],45:['Hardening Grid',['NO'],['CI'],['PR.PS'],['Audyt i bezpieczna konfiguracja']],46:['Shield Rollout',['DC','NO'],['ARCH','CI'],['PR.PS','PR.AA'],['Odbiór zmiany i niepewność pomiarowa']],47:['Relay Triage',['DC','NO'],['CI'],['PR.IR'],['Alokacja zasobów i kontrola SLA']],48:['Route Labyrinth',['NO'],['ARCH'],['PR.IR'],['Trasowanie i wiarygodność telemetrii']],49:['Outlier Clinic',['DC'],['EDU'],['GV.OV'],['Statystyczna ocena skuteczności szkolenia']],50:['Assurance Matrix',['SS'],['AUD'],['GV.OV'],['Zakres ryzyka i niezależna kwalifikacja']],51:['Script Sentinel',['DC'],['RES'],['DE.CM'],['Reguła DSL i walidacja alarmów']],52:['Evidence Foundry',['DC'],['DF'],['RS.AN'],['Pozyskanie i integralność dowodów']],53:['Session Mosaic',['IR','DC'],['IR'],['DE.AE','RS.AN'],['Korelacja sesji i zakres incydentu']],54:['Ledger Eclipse',['IR','DF'],['IR'],['RS.AN'],['Weryfikacja łańcucha skrótów i kotwicy']],55:['Read-only Vault',['DF'],['DF'],['RS.AN'],['Wirtualna partycja tylko do odczytu']],56:['Supply Chain Atlas',['SS'],['CI'],['GV.SC'],['Zależności dostawców i kontrole ryzyka']],57:['Policy Collision',['SS','NO'],['CI'],['PR.AA'],['Weryfikacja reguł dostępu']],59:["Echo Desk",["TA"],["CTI"],["DE.AE"],["Decyzja dyżurnego"]], 60:["Hypothesis Room",["TA"],["CTI"],["DE.AE"],["Zapieczętowany pomiar"]], 62:["Dispatch Window", ["TA"], ["CTI"], ["DE.AE"], ["Sprostowanie"]],63:["Acceptance Bay", ["SS"], ["AUD"], ["GV.OV"], ["Ponowny odbiór"]],65:['Tender Fortress',['SS'],['RISK'],['GV.SC'],['Kwalifikacja ofert i kontrole C-SCRM']],66:['Recovery Clock',['NO'],['RISK'],['RC.RP'],['BIA i harmonogram odtworzenia']],68:["Qualification Gate",["SS"],["EDU"],["GV.RR"],["Podpis asesora"]],69:["Lease Boundary",["DF"],["DF"],["RS.AN"],["Wycofany dowód"]],71:["Decision Window",["TA"],["CTI"],["GV.OV"],["Odprawa decydenta"]],72:["Field Context",["IR"],["CTI"],["DE.AE"],["Aktualizacja meldunku"]],76:["Custody Tribunal",["DF","DE"],["DF"],["RS.AN"],["Łańcuch dowodowy"]],77:["Mail Evidence",["DF","DE"],["DF","AUD"],["RS.AN"],["Pozyskanie poczty"]],79:["Mirror Bench",["DF","DE"],["DF"],["RS.AN"],["Zweryfikować kopię bitową, odtworzyć kolejność segmentów i udokumentować wydanie właściwego materiału."]],80:["Clock Drift",["DF","DE"],["DF"],["RS.AN"],["Skorelować dwa zegary sensorów i odróżnić instancje procesu o tym samym PID, zachowując zakres zgody."]],82:["Temporal Nexus",["DF","DE"],["DF"],["RS.AN"],["Zrekonstruować chronologię potwierdzonego zdarzenia sieciowego na podstawie przedziałów niepewności, wykluczyć duplikaty źródeł i skorygować ocenę po otrzymaniu sprostowania."]],83:["Seizure Command",["DF","DE"],["DF"],["RS.AN"],["Wybrać urządzenia w granicach mandatu, ocenić bezpieczną izolację według zatwierdzonej polityki, zaplanować transport materiału przy ograniczonej pojemności i sprawdzić pokwitowania."]],85:["Causal Verdict",["DF","DE"],["DF"],["RS.AN"],["Odtworzyć związek między potwierdzonymi zdarzeniami, odczytać sygnatury telemetryczne, odróżnić przypisanie sesji od przypisania osoby i skorygować wniosek po wycofaniu dowodu."]],86:["Artifact Compass",["DF","DE"],["DF"],["RS.AN"],["Rozpoznać system operacyjny na podstawie niezależnych artefaktów, odczytać sygnatury plików, wykryć niespójne ślady i sklasyfikować materiał z podaniem ograniczeń wniosku."]],88:["Evidence Cartographer",["DF","DE"],["DF"],["RS.AN"],["Zaplanować selektywną analizę obrazu śledczego w ograniczonym budżecie, zbadać różnice bitowe, zinterpretować granice partycji i sprawdzić integralność kopii."]],89:["Hypothesis Lab",["DF","DE"],["DF"],["RS.AN"],["Porównać konkurencyjne hipotezy o uszkodzeniu syntetycznego rekordu, odtworzyć brakujący bajt, potwierdzić wynik niezależnym skrótem i ograniczyć raport do adekwatnych informacji."]],91:["Scene Sentinel",["DF","DE"],["DF"],["RS.AN"],["Zabezpieczyć miejsce incydentu w granicach mandatu, rozróżnić dane trwałe i ulotne oraz udokumentować stan dowodów i przekazanie."]],92:["Escalation Chamber",["DF","DE"],["DF"],["RS.AN"],["Stosować fikcyjną procedurę eskalacji, ocenić ryzyko rezydualne i odróżnić potwierdzone fakty od przypuszczeń w raporcie po incydencie."]],94:["Signature Foundry",["DF","DE"],["DF"],["RS.AN"],["Skalibrować syntetyczny skaner nośników, rozpoznawać sygnatury z uwzględnieniem fałszywych alarmów, wydobywać materiał do analizy i zachować integralność dowodów."]],95:["Behavior Observatory",["DF","DE"],["DF"],["RS.AN"],["Przeprowadzić kontrolowany eksperyment na modelu aplikacji, zrekonstruować obserwowane skutki jej zachowania i przygotować raport ograniczony do potwierdzonych faktów."]],96:["Packet Tribunal",["DF","DE"],["DF"],["RS.AN"],["Zrekonstruować przepływy w syntetycznej sieci, odróżniać próbę naruszenia od potwierdzonego zdarzenia i zaplanować dalsze czynności na podstawie wiarygodnych dowodów."]],93:["Imaging Dock",["DF","DE"],["DF"],["RS.AN"],["Przygotować syntetyczny nośnik i zestaw do obrazowania, rozpoznać typy nośników, przetestować blokadę zapisu i zweryfikować kopię zakresu danych."]],90:["Joint Accord",["DF","DE"],["DF"],["RS.AN"],["Skoordynować fikcyjne zespoły prowadzące czynności na wspólnym zasobie, wyznaczyć bezkolizyjny harmonogram, zmienić go po cofnięciu zgody i bezpiecznie przekazać minimalny zakres informacji."]],87:["Field Toolkit",["DF","DE"],["DF"],["RS.AN"],["Skonfigurować syntetyczny zestaw śledczy w granicach mandatu, sprawdzić integralność narzędzi, dobrać harmonogram pozyskania i zweryfikować niezależną próbę kontrolną."]],84:["Evidence Assembly",["DF","DE"],["DF"],["RS.AN"],["Dobrać narzędzie do uprawnionego pozyskania danych, odtworzyć fragmenty strumienia według offsetów, zweryfikować skrót z niezależnym źródłem i wybrać magazyn spełniający warunki zachowania dowodu."]],81:["Sector Atlas",["DF","DE"],["DF"],["RS.AN"],["Wyznaczyć granice obrazu, odnaleźć luki w odczycie i odróżnić integralność pliku od kompletności pozyskania."]],78:["Preservation Vault",["DF","DE"],["DF"],["RS.AN"],["Zachowanie integralności"]],74:["Patch Triage",["SS"],["RISK"],["ID.RA","PR.PS"],["Plan napraw i odbiór"]],75:["Control Confidence",["SS"],["AUD"],["GV.OV","DE.AE"],["Niezależna ocena skuteczności"]],73:["Ledger Replay",["SS"],["CI"],["PR.PS"],["Odbiór poprawki"]],70:["Question Budget",["TA"],["CTI"],["DE.AE"],["Odpowiedź zastępcza"]],67:['Incident Chronicle',['IR','TA'],['CTI'],['RS.AN'],['Raport i sprostowanie incydentu']],64:["Denominator Shift", ["DC"], ["AUD"], ["GV.OV"], ["Spóźnione sprawy"]],61:["Quiet Watch",["TA"],["CTI"],["DE.AE"],["Cisza czy luka?"]], 58:['Privacy Lens',['SS'],['PRIV'],['GV.RM','PR.DS'],['Ocena wpływu na prywatność']],
41:['Trace Loom',['DC','NO'],['RES'],['DE.AE'],['Korelacja sesji i walidacja sygnatury']],
42:['Mirror Trial',['SS'],['EDU'],['GV.OV'],['Ocena transferu szkolenia']],
39:['Shift Architect',['SS'],['CISO'],['GV.RR'],['Planowanie następstwa dyżuru']],
40:['Echo Circuit',['NO'],['IR'],['DE.CM'],['Weryfikacja toru po przełączeniu']],
37:['Intent Relay',['SS'],['LEGAL'],['PR.DS'],['Routing zgłoszeń i projekcja XML']],
38:['Blind Panel',['SS'],['AUD'],['GV.RR'],['Opis stanowiska i audyt kwalifikacji']],
35:['Clock Divide',['IR','NO'],['IR'],['RS.AN'],['Atrybucja po korekcie czasu i deduplikacji']],
36:['Broken Index',['SS'],['EDU'],['GV.PO'],['Odbiór mapy wiedzy i ocena transferu szkolenia']],
33:['Wireless Witness',['NO'],['IR'],['DE.CM'],['Weryfikacja obserwacji WLAN']],
34:['Capture Window',['IR'],['IR'],['RS.AN'],['Korelacja przepływu z potwierdzeniem zapisu']],
31:['Signal Margin',['NO'],['CI'],['DE.CM'],['Odbiór infrastruktury na podstawie niezależnych pomiarów']],
32:['Failover Trace',['NO'],['CI'],['PR.IR'],['Weryfikacja toru awaryjnego i ciągłości kontroli']],
30:['Maintenance Window',['NO'],['CI'],['PR.IR'],['Odbiór techniczny i decyzja o wycofaniu zmiany']],
28:['Minimum Disclosure',['SS'],['PRIV'],['PR.DS'],['Minimalizacja danych na styku z partnerem']],
23:['Raster Echo',['DF'],['DF'],['RS.AN'],['Rekonstrukcja bajtów i kontrola ramki']],
24:['Threshold Watch',['SS'],['AUD'],['DE.CM'],['Ocena wyników klasyfikatora']],
25:['Last Dispatch',['IR'],['IR'],['RS.CO'],['Rekonstrukcja i przekazanie incydentu']],
22:['Failover Quorum',['SS'],['IR'],['RC.RP'],['Ocena odporności i planów odtworzenia']],
17:['Retention Gap',['SS'],['IR'],['DE.CM'],['Retencja logów i odstępstwa']],
18:['Certificate Watch',['SS'],['CI'],['PR.PS'],['Monitoring certyfikatów']],
19:['Sealed Image',['DF'],['DF'],['RS.AN'],['Stan kopii dowodowej']],
16:['Clock Skew',['IR'],['IR'],['RS.AN'],['Korelacja zdarzeń i normalizacja czasu']],
14:['Recovery Window',['SS'],['IR'],['RC.RP'],['Weryfikacja kopii','Ocena próby odtworzenia']],
12:['Malware Autopsy',['DF','DE','IR'],['DF','IR'],['DE.AE','RS.AN'],['Analiza statycznych raportów','Identyfikacja IOC','Ocena reakcji na incydent']]
};
const tks={"K0805":"Narzędzia i techniki konsoli","K0793":"Rozszerzenia plików","K1281":"Typy i cechy danych","K0817":"Narzędzia korelacji zdarzeń","K1152":"Techniki ekstrakcji dowodów","K1155":"Techniki zachowania dowodów","K1193":"Techniki analizy pakietów","S0156":"Analiza pakietów","K0792":"Konfiguracje sieci","K0837":"Techniki hardeningu","K0724":"Zasady reagowania na incydenty","K0809":"Charakterystyka danych śledczych","K0751":"Zagrożenia systemowe","K0829":"Procedury tworzenia kont"}, coded={"1":["K0805","K1281"],"2":["K0805","K1281"],"3":["K0805","K1152"],"4":["K0805","K1281","K1152"],"5":["K0817","K0724"],"6":["K0793","K1155","K0809"],"7":["K1193","S0156","K0792"],"8":["K0837","K0805"],"9":["K0809","K0817"],"10":["K1152","K1281","K0809"],"11":["K0817","K0724","K0751"],"12":["K0751","K0724","K0809"]}, ecsfRefs={"DF":["ECSF 2.11","2529.2 (ESCO)"],"IR":["ECSF 2.2","2529.7 (ESCO)"],"CI":["ECSF 2.8"],"CTI":["ECSF 2.4"]}; 
function codes(parent,missions,solved){const d=el('details');d.open=true;d.append(el('summary','NIST NICE — konkretne elementy (mapowanie robocze)'));for(const kind of ['T','K','S']){const ids=[...new Set(missions.flatMap(n=>coded[n]||[]))].filter(id=>id.startsWith(kind));const section=el('details');section.open=true;section.append(el('summary',kind+' — '+({T:'Zadania',K:'Wiedza',S:'Umiejętności'}[kind])+' · '+ids.length));for(const id of ids){const ns=missions.filter(n=>(coded[n]||[]).includes(id));section.append(el('p',id+' — '+tks[id]+' · '+ns.map(n=>(solved?.has(n)?'✓ ':'')+'OP '+String(n).padStart(3,'0')).join(', ')+' · częściowe pokrycie treningowe'));}if(!ids.length)section.append(el('p','Brak zweryfikowanego przypisania; nie oznacza braku kompetencji.'));d.append(section)}d.append(el('small','Kody roboczo sprawdzone w katalogach referencyjnych; pełna walidacja względem wersjonowanego źródła NIST pozostaje wymagana.'));source(d,'Katalog NICE','https://www.nist.gov/itl/applied-cybersecurity/nice/nice-framework-resource-center/nice-framework-current-versions');parent.append(d)}
const $=id=>document.getElementById(id);
function el(tag,value,cls){const x=document.createElement(tag);if(value!==undefined)x.textContent=value;if(cls)x.className=cls;return x}
let snapshot=null,view=false;
const tab=$('competencies-tab'),panel=$('competencies-panel'),detail=$('mission-competencies');
function source(parent,label,url){const a=el('a',label);a.href=url;a.target='_blank';a.rel='noopener noreferrer';parent.append(a)}
const pl={DF:'Informatyka śledcza',DE:'Analiza dowodów cyfrowych',DC:'Obrona cybernetyczna',IR:'Reagowanie na incydenty',TA:'Analiza zagrożeń',SS:'Bezpieczeństwo systemów',NO:'Operacje sieciowe',CTI:'Wywiad o cyberzagrożeniach',CI:'Wdrażanie zabezpieczeń'};
let filter='all',query='';const enisa=$('enisa-tab');
Object.assign(profiles,{CISO:'Chief Information Security Officer',LEGAL:'Cyber Legal, Policy & Compliance Officer',ARCH:'Cybersecurity Architect',AUD:'Cybersecurity Auditor',EDU:'Cybersecurity Educator',RES:'Cybersecurity Researcher',RISK:'Cybersecurity Risk Manager',PEN:'Penetration Tester'});
let official=null,officialError='',officialPending=false;
function loadOfficial(){if(official||officialPending)return;officialPending=true;officialError='';fetch('./genesis-nice-official.json',{cache:'no-cache'}).then(r=>{if(!r.ok)throw Error('HTTP '+r.status);return r.json()}).then(d=>{const es=d.elements,rs=es.filter(e=>e.element_type==='work_role');if(rs.length!==42)throw Error('Nieoczekiwana liczba ról');const index=new Map(es.map(e=>[e.element_identifier,e]));const links=new Map(rs.map(e=>[e.element_identifier,new Set()]));for(const rel of d.relationships){const role=rel.source_element_identifier,id=rel.dest_element_identifier;if(links.has(role)&&['task','knowledge','skill'].includes(index.get(id)?.element_type))links.get(role).add(id)}if([...links.values()].some(s=>!s.size)||[...links.values()].reduce((n,s)=>n+s.size,0)!==5410)throw Error('Niepełne relacje ról — wymagana walidacja formatu');official={rs,index,links,categories:new Map(d.relationships.filter(r=>index.get(r.source_element_identifier)?.element_type==='category'&&links.has(r.dest_element_identifier)).map(r=>[r.dest_element_identifier,index.get(r.source_element_identifier).title]))};}).catch(e=>officialError=e.message).finally(()=>{officialPending=false;if(view==='nice')render()})}
let earned=new Map();
async function assessmentRpc(name,args={}){return genesisPaidAccess.rpc(name,args)}
async function refreshEarned(){earned.clear();try{await loadStageMap();const rows=await assessmentRpc('agc_ctf_competency_progress');earned=new Map(rows.map(x=>[x.framework+':'+x.id,x]))}catch{}if(view)render();if(activeCareer&&document.body.dataset.trainingView==='career'&&!$('career-training')?.hidden)renderCareer()}
let stageMap = [];
let catalogRequest;
function loadStageMap() {
  if (!catalogRequest) catalogRequest = assessmentRpc('agc_ctf_stage_catalog')
    .then(rows => { stageMap = rows; return rows })
    .catch(error => { catalogRequest = null; throw error });
  return catalogRequest;
}
function mapped(key) {
  return stageMap.some(row => row.framework + ':' + row.element_id === key);
}
const questions = {
  ...window.GenesisDecisionLabs.questions,
  ...window.GenesisFieldSim.questions,
  ...window.GenesisObservatory.questions,
  1: ['Podaj format zapisu artefaktu.', 'Odkoduj próbkę do tekstu ASCII.', 'Ile bajtów zajmuje odkodowana próbka?', 'Oblicz SHA-256 odkodowanej próbki poleceniem sha256text TEKST.', 'Złóż raport FORMAT|BAJTY|SHA-256|DECYZJA. Wybierz PRESERVE lub DISCARD.'],
  2: ['Odczytaj gateway:/logs/transmissions.log i podaj zaakceptowany identyfikator.', 'Rozpoznaj kodowanie zaakceptowanego pliku.', 'Oblicz SHA-256 pliku w vault:/signals i porównaj z manifestem SOC. Podaj skrót.', 'Odkoduj wybraną transmisję i podaj pełną treść.', 'Złóż raport ID|SHA-256|DECYZJA. Wybierz PRESERVE lub DISCARD.']
};
Object.assign(questions,window.genesisCaseWorkbench.questions,{
  13:['Porównaj rejestr przekazania z polityką. Podaj ID dowodu, którego odbiorca nie pokwitował.', 'Oblicz SHA-256 pliku o tym ID i porównaj z manifestem. Podaj obliczony skrót.', 'Złóż raport ID|PRZYCZYNA|DECYZJA. Przyczyny: MISSING_RECEIPT lub HASH_MISMATCH. Decyzje: RELEASE lub HOLD.'],
  20:["Podaj ID sensora przekraczającego limit ciszy poza aktywnym oknem prac.","Podaj OSTATNI_SYGNAŁ_MIN|MINUTA_OCENY|LIMIT_MIN.","Złóż raport ID|MINUTY_PONAD_LIMIT|DECYZJA. Wybierz ESCALATE lub MONITOR."],
  21:["Podaj ID aktywnego grantu wycofanej usługi bez zatwierdzonego przejęcia.","Podaj ID_USŁUGI|WŁAŚCICIEL|STATUS_PRZEJĘCIA.","Złóż raport ID_GRANTU|ZAKRES|DECYZJA. Wybierz REVOKE_GRANT lub KEEP."],






  22:["Podaj ID najszybszego planu spełniającego warunki odtworzenia.","Podaj dwie niezależne domeny z poprawną próbą poza ośrodkiem podstawowym, alfabetycznie, rozdzielone przecinkiem.","Złóż raport ID_PLANU|CZAS_PRÓBY_MIN|ZAPAS_DO_RTO_MIN|DECYZJA. Wybierz ACTIVATE lub REJECT."],
  17:["Podaj ID źródła ze zbyt krótką retencją bez ważnego odstępstwa.","Podaj KLASA|DNI_OBECNE|DNI_WYMAGANE.","Złóż raport ID|BRAKUJĄCE_DNI|DECYZJA. Wybierz EXTEND lub KEEP."],
  18:["Podaj ID certyfikatu wymagającego odnowienia według polityki.","Podaj SERWIS|DNI_DO_WYGAŚNIĘCIA|STATUS_NASTĘPCY.","Złóż raport ID|WŁAŚCICIEL|DECYZJA. Wybierz RENEW lub MONITOR."],
  19:["Podaj ID kopii SEALED, której SHA-256 różni się od wpisu w manifeście.","Podaj rzeczywisty SHA-256 treści tej kopii.","Złóż raport ID|OCZEKIWANY_SHA256|DECYZJA. Wybierz QUARANTINE_COPY lub ACCEPT."],
  15:['Podaj ID reguły ACL przyznającej uprawnienie poza rolą bez aktywnego wyjątku.', 'Podaj KONTO|NADMIAROWE_PRAWO|PRAWO_ROLI dla wskazanej reguły.', 'Złóż raport ID_REGUŁY|STATUS_WYJĄTKU|DECYZJA. Wybierz KEEP, REVOKE_EXPORT lub REVOKE_ALL zgodnie z zasadą minimalnych uprawnień.'],
  16:['Podaj identyfikator trace, w którym wystąpił alert integralności.', 'Przelicz czas każdego zdarzenia tego śladu na UTC. Wpisz trzy ID zdarzeń od najwcześniejszego, rozdzielając je przecinkiem.', 'Złóż raport TRACE|POCZĄTEK_UTC|KONIEC_UTC|CZAS_TRWANIA. Użyj sekund od początku ćwiczenia.'],
  14:['Wybierz najświeższą poprawnie przetestowaną kopię zgodną z RPO i RTO. Podaj jej ID.', 'Sprawdź integralność wybranej kopii względem manifestu. Podaj rzeczywisty SHA-256 pliku.', 'Złóż raport ID|WIEK_MIN|CZAS_ODTWORZENIA_MIN|DECYZJA. Wybierz RESTORE lub REJECT.'],
  3:['Z dziennika gateway:/logs/capture.log odczytaj ID odrzuconego fragmentu.','Użyj soc:/evidence/order.csv. Połącz treści zaakceptowanych fragmentów bez separatorów i podaj strumień przed transformacją.','Zapisz raport METODA|FLAGA. Dla odwrócenia znaków użyj nazwy REVERSE.'],
  4:['Wskaż ID fragmentu odrzuconego w dzienniku przechwycenia.','Według order.csv połącz treści w jeden strumień HEX. Podaj wynik przed dekodowaniem.','Zapisz raport METODA+METODA|FLAGA. Nazwy operacji to HEX dla dekodowania i REVERSE dla odwrócenia znaków.'],
  5:['Podaj identyfikator żądania wspólny dla trzech powiązanych zdarzeń.','Wypisz trzy źródła zdarzeń w porządku czasowym, małymi literami, oddzielając je przecinkami.','Złóż raport AKTOR|REQ-ID|DECYZJA. Wybierz MONITOR lub CONTAIN na podstawie potwierdzonego dostępu.'],
  6:['Dopasuj numer sprawy SOC do manifestu vault. Podaj ID dokumentu.','Oblicz SHA-256 treści dokumentu i porównaj z manifestem. Podaj skrót.','Zapisz raport DOC-ID|FLAGA|DECYZJA. Wybierz PRESERVE lub DISCARD zgodnie z wynikiem kontroli.'],
  7:['Wskaż ID przepływu, którego pakiety zawierają numerowaną sekwencję danych.','Podaj ŹRÓDŁO|CEL|PROTOKÓŁ dla wybranego przepływu. Protokół zapisz wielkimi literami.','Połącz fragmenty według numerów sekwencji. Złóż raport FLOW-ID|ODTWORZONA_TREŚĆ.'],
  8:['Porównaj stan hosta z polityką SOC. Podaj rosnąco ID wszystkich niezgodnych kontroli, oddzielone przecinkami.','Dla pliku z odchyleniem uprawnień podaj ŚCIEŻKA|TRYB_OBECNY|TRYB_WYMAGANY.','Połącz fragmenty z recovery.csv dla aktualnej sprawy. Złóż raport GCW-ID|FLAGA|DECYZJA. Wybierz ACCEPT lub REMEDIATE.']
});
async function foundation(mission,files) {
  const root = el('section', undefined, 'skill-card stage-assessment');
  detail.append(root);
  let stage = 0, pending = false;
  const active = () => root.isConnected && Number(detail.dataset.mission) === mission && !document.getElementById('lab')?.hidden;
  async function draw(action='state', answer='') {
    if(pending || !active()) return;
    pending = true;
    try {
      const args = {p_action:action, p_answer:answer};
      if (mission >= 2) args.p_stage = stage;
      if (mission >= 3) args.p_mission = mission;
      const d = await assessmentRpc(mission === 1 ? 'agc_ctf_foundation' : mission===2?'agc_ctf_signal_stage':'agc_ctf_operation_stage', args);
      if (!active()) return;
      if(!Number.isInteger(d.stage) || d.stage < 0 || d.stage > questions[mission].length) throw Error('Serwer zwrócił nieprawidłowy stan etapu.');
      stage = d.stage;
      if(mission>=44&&mission<=96&&files){if(d.stageFiles)Object.assign(files,d.stageFiles);document.dispatchEvent(new CustomEvent('genesis:console-stage',{detail:{mission,stage}}));}
      detail.dataset.validatedStage=String(stage);
      detail.querySelector('.competency-tracking')?.dispatchEvent(new Event('assessment-state'));
      root.replaceChildren(el('h3', 'Raport operacyjny · '+stage+'/'+questions[mission].length));
      if (d.supplement) root.append(el('h4','Niezależny pomiar kontrolny'),el('p',d.supplement));
      if (mission===30 && d.retest) {
        const measurement=d.retest;
        root.append(el('h4','Pomiar kontrolny po decyzji'),
          el('p','Pierwsza decyzja: '+measurement.first_decision+'. Łącze UP. Wysłano '+measurement.sent+' pakietów, odebrano '+measurement.received+'.'),
          el('p','Zastosuj próg ze zlecenia do nowego wyniku. Możesz podtrzymać lub zmienić decyzję.'));
      }
      if (d.artifact) root.append(el('p','Próbka do analizy'), el('code', d.artifact));
      if (action==='answer') {
        genesisAnswerFeedback({...d,trainingPrompt:questions[mission][stage]},d.accepted);
        const feedback = el('p',d.accepted?'✓ Etap zaliczony przez serwer.':'Odpowiedź nie została zaliczona.');
        feedback.setAttribute('role','status'); root.append(feedback);
        if (d.accepted) void refreshEarned().catch(error=>console.warn('Passport refresh:',error.message));
      }
      if (stage === questions[mission].length) {
        if(d.flag)root.append(el('p','Flaga do zatwierdzenia'),el('code',d.flag));
        const report=await assessmentRpc('agc_ctf_foundation_report',{p_mission:mission});
        if(!active())return;
        root.append(el('p','Potwierdzone elementy NICE: '+report.nice+' · ECSF: '+report.ecsf+' · użyte podpowiedzi: '+report.hints));
        root.append(el('p','Raport zatwierdzony. Serwer potwierdził wszystkie wymagane etapy. Prześlij odzyskaną flagę, aby zaliczyć zadanie i otworzyć omówienie.'));
        return;
      }
      if(mission>=88&&mission<=90)window.GenesisDecisionLabs.render(mission,stage,files,root);
      if(mission>=91&&mission<=93)window.GenesisFieldSim.render(mission,stage,files,root);
      if(mission>=94&&mission<=96)window.GenesisObservatory.render(mission,stage,files,root);
      if(mission>=39&&mission<=43){
        window.genesisCaseWorkbench.fieldDecision(root,mission,stage,files,questions[mission][stage],value=>draw('answer',value));
        return;
      }
      const form=el('form'), label=el('label',questions[mission][stage]), input=el('input'), button=el('button','Sprawdź etap');
      input.required=true; input.maxLength=256; input.autocomplete='off'; input.spellcheck=false;
      button.type='submit';
      input.setAttribute('enterkeyhint','send');
      input.addEventListener('focus',()=>window.genesisDismissAnswerFeedback?.('campaign-stage'));
      label.append(input); form.append(label,button); root.append(form);
      const submit = event => {
        event.preventDefault();
        if(button.disabled||pending||!active()||!form.reportValidity())return;
        button.disabled=true;window.genesisDismissAnswerFeedback?.('campaign-stage');void draw('answer',input.value);
      };
      // Explicit button action as well as native form submission (keyboard / assistive technology).
      button.addEventListener('click',submit);
      form.addEventListener('submit',submit);
    } catch(error) {
      if(!active())return;
      const retry=el('button','Wczytaj aktualny etap'); retry.type='button'; retry.onclick=()=>draw();
      const message=el('p',error.message);message.setAttribute('role','alert');
      root.replaceChildren(el('h3','Raport operacyjny · '+stage+'/'+questions[mission].length),message,retry);
    } finally {pending=false;}
  }
  await draw();
}
function caseFiles(files) {
  const panel=el('section',undefined,'skill-card stage-assessment');
  panel.append(el('h3','Archiwum sprawy'),el('p','Wybierz materiał do odczytu. Te same pliki są na hoście archive w katalogu /evidence.'));
  const select=el('select');
  select.setAttribute('aria-label','Materiał sprawy');
  for(const path of Object.keys(files).sort()){
    const option=el('option',path.split('/').pop());option.value=path;select.append(option);
  }
  select.value=files['/evidence/policy.txt'] ? '/evidence/policy.txt' : select.options[0].value;
  const body=el('pre'),digest=el('p'),verify=el('button','Oblicz SHA-256 pliku');
  body.style.whiteSpace='pre-wrap';body.style.overflowWrap='anywhere';
  const show=()=>{body.textContent=files[select.value];digest.textContent=''};
  verify.onclick=async()=>{
    const path=select.value;
    try{
      const bytes=await crypto.subtle.digest('SHA-256',new TextEncoder().encode(files[path]));
      if(select.value===path)digest.textContent=Array.from(new Uint8Array(bytes),b=>b.toString(16).padStart(2,'0')).join('');
    }catch{digest.textContent='Nie udało się obliczyć skrótu.'}
  };
  select.onchange=show;show();panel.append(select,body);if(files['/evidence/manifest.csv'])panel.append(verify,digest);return panel;
}
const nicePolish = {
  K1015:'Znajomość zasad i praktyk topologii sieci.', S0418:'Stosowanie bezpiecznych architektur sieciowych.', T2031:'Rozpoznawanie luk w architekturze sieci OT.',
  K1114:'Znajomość zarządzania pojemnością.', S0854:'Wykonywanie analizy danych.', T1065:'Określanie wymagań dotyczących pojemności danych.',
  K1084:'Znajomość mechanizmów ochrony prywatności danych.', S0814:'Rozpoznawanie problemów prywatności na połączeniach z partnerami.', T1882:'Ustalanie zgodności projektów z organizacyjnymi zasadami prywatności i bezpieczeństwa danych.',
  K0914:'Znajomość narzędzi i technik analizy binarnej.', S0621:'Umiejętność wykonywania analizy binarnej.', T1324:'Przetwarzać dowody cyfrowe.',
  K1219:'Znajomość procesów statystycznych.', S0956:'Umiejętność oceny wydajności algorytmów.', T1506:'Analizować wyniki testów oprogramowania i sprzętu.',
  K0946:'Znajomość zasad i procedur raportowania incydentów.', S0579:'Umiejętność przygotowywania raportów.', T1241:'Dokumentować incydenty cyberbezpieczeństwa.',
  K0971:'Znajomość zasad i procedur rejestrowania zdarzeń.',
  S0532:'Umiejętność analizowania konfiguracji oprogramowania.',
  T1578:'Monitorować konfiguracje systemów i serwerów.',
  K1239:'Znajomość zasad i praktyk zarządzania certyfikatami.',
  K0796:'Znajomość zasad i procedur zabezpieczania dowodów cyfrowych.',
  S0757:'Umiejętność weryfikacji integralności plików.',
  T1542:'Dokumentować pierwotny stan dowodów cyfrowych.',
  K0685:'Znajomość zasad i praktyk kontroli dostępu.',
  S0950:'Umiejętność przeglądania list kontroli dostępu i reguł zapory sieciowej.',
  T1548:'Ocenić, czy mechanizmy kontroli dostępu są odpowiednie.',
  K0817:'Znajomość narzędzi i technik korelacji zdarzeń.',
  S0859:'Umiejętność korelowania zdarzeń.',
  T1489:'Skorelować dane dotyczące incydentu.'
};
function niceDescription(id,statement){
  return statement+(nicePolish[id]?' · PL: '+nicePolish[id]:'');
}
async function missionAssessment(mission,files) {
  detail.replaceChildren();
  delete detail.dataset.validatedStage;
  const tracking=el('details',undefined,'skill-card competency-tracking');
  const summary=el('summary','Competency Tracking · pobieranie mapowań');
  tracking.append(summary);detail.append(tracking);
  detail.dataset.mission=String(mission);
  if(files){if(mission>=23&&mission<=87)detail.append(window.genesisCaseWorkbench.view(mission,files));if(mission<44)detail.append(caseFiles(files));}
  if(questions[mission]) foundation(mission,files);
  else {
    const report=el('p'); detail.append(report);
    tracking.addEventListener('assessment-state',async()=>{
      if(Number(detail.dataset.validatedStage)!==3)return;
      try {
        const data=await assessmentRpc('agc_ctf_foundation_report',{p_mission:mission});
        if(report.isConnected)report.textContent='Raport zatwierdzony · NICE '+data.nice+' · ECSF '+data.ecsf+' · użyte podpowiedzi '+data.hints;
      } catch(error){if(report.isConnected)report.textContent=error.message}
    });
  }
  try {
    const rows=(await loadStageMap()).filter(r=>r.mission===mission);
    summary.textContent='Competency Tracking · '+rows.length+(rows.length===4?' mapowania':' mapowań');
    function paint() {
      const stage=Number(detail.dataset.validatedStage||0);
      tracking.replaceChildren(summary);
      for(const r of rows) tracking.append(el('p',(r.stage<=stage?'✓ ':'')+'Etap '+r.stage+' · '+(r.framework==='nice'?'NIST NICE':'ENISA ECSF')+' · '+r.element_id+(r.framework==='nice'&&r.description?' — '+niceDescription(r.element_id,r.description):'')+' · '+r.weight+' p.p.'));
    }
    if(!tracking.isConnected)return;
    paint();
    tracking.addEventListener('assessment-state',paint);
  } catch(error) {summary.textContent='Competency Tracking · '+error.message}
}
document.addEventListener('genesis:lab-stage',event=>{
  if(Number(detail.dataset.mission)!==event.detail.mission)return;
  detail.dataset.validatedStage=String(event.detail.stage);
  detail.querySelector('.competency-tracking')?.dispatchEvent(new Event('assessment-state'));
  if(event.detail.stage)refreshEarned();
});
function pct(key){return Number(earned.get(key)?.progress||0)}
function itemMeter(key){const d=el('div',undefined,'passport-role-meter');for(const [label,value] of [['Postęp szkoleniowy',pct(key)],['Samodzielność',Number(earned.get(key)?.independent_progress||0)]]){const p=el('progress');p.max=100;p.value=value;p.className=label==='Samodzielność'?'independent-meter':'training-meter';d.append(el('small',label+' '+value+'%'),p)}return d}
function passport(title,version,count,total){panel.dataset.passport=view;const hero=el('header',undefined,'passport-hero');const mark=el('div','G / CYBER PASSPORT','passport-mark');hero.append(mark,el('h2',title),el('p',version+' • Osobisty profil szkoleniowy GENESIS'));const stats=el('div',undefined,'passport-stats');for(const [v,l] of [[count,'Role zawodowe'],[total,'Wymagania ról'],[[...earned.keys()].filter(k=>k.startsWith(view==='nice'?'nice:':'ecsf:')).length,'Elementy z dowodem']]){const b=el('div');b.append(el('strong',String(v)),el('span',l));stats.append(b)}hero.append(stats,el('small','Postęp obliczany z dowodów zaakceptowanych przez serwer.'));panel.replaceChildren(hero)}
function roleMeter(d,total,done=0){const pctRole=total?100*done/total:0;const meter=el('div',undefined,'role-overview');const ring=el('div',pctRole.toFixed(1)+'%','role-ring');ring.style.setProperty('--p',pctRole+'%');const info=el('div');info.append(el('strong',done.toFixed(2)+' / '+total),el('small','Ekwiwalent pokrycia szkoleniowego'));meter.append(ring,info);d.querySelector('summary').append(meter)}
function groupMeter(g,label,keys){const n=keys.length,p=n?keys.reduce((s,k)=>s+pct(k),0)/n:0;const summary=el('summary',label+' · '+n+' elementów');const bar=el('progress');bar.max=100;bar.value=p;summary.append(el('small',p.toFixed(1)+'% pokrycia'),bar);g.classList.add('passport-group');g.append(summary)}
function competencyCard(key,id,description){if(key.startsWith('nice:')){
 const code=key.slice(5);
 const statement=official?.index.get(code)?.text||stageMap.find(row=>row.framework==='nice'&&row.element_id===code)?.description||description;
 description=niceDescription(code,statement);
}const card=el('section',undefined,'passport-element');const top=el('div',undefined,'element-top');const kind=key.startsWith('nice:')?({T:'TASK',K:'KNOWLEDGE',S:'SKILL'}[id[0]]||''):'';top.append(el('strong',id),el('small',kind),el('span',pct(key)+'%'));card.append(top,el('p',description));if(key==='nice:S0626')card.append(el('small','Umiejętność rozpoznawania popularnych technik kodowania.'));if(key==='nice:K1094')card.append(el('small','Wiedza dotycząca danych szesnastkowych.'));if(key==='ecsf:skills:Collect information while preserving its integrity')card.append(el('small','Pozyskiwanie informacji z zachowaniem jej integralności.'));card.append(itemMeter(key));card.append(el('small','Ścieżka rozwoju kompetencji'));const steps=el('div',undefined,'competency-path');for(const threshold of [20,40,60,80,100]){const step=el('div',undefined,'path-step');const reached=pct(key)>=threshold;step.append(el('strong',reached?'✓':threshold+'% ',reached?'path-reached':'path-pending'),el('small',threshold+'%'));steps.append(step)}card.append(steps);const missions=el('div',undefined,'element-missions path-missions');missions.append(el('h4','Powiązane zadania praktyczne'));const matches=stageMap.filter(r=>r.framework+':'+r.element_id===key);
for(const row of matches){const button=el('button','OP'+String(row.mission).padStart(3,'0')+' · etap '+row.stage+' · '+row.weight+' p.p.','path-mission');button.onclick=()=>{show(false);window.genesisOpenMission(row.mission)};missions.append(button)}
if(!matches.length)missions.append(el('small','Brak przypisanego zadania'));card.append(missions);return card}
function pathMissions(keys){
 const required=new Set(keys);
 return [...new Set(stageMap.filter(row=>required.has(row.framework+':'+row.element_id)).map(row=>Number(row.mission)))].sort((a,b)=>a-b);
}
function completedMission(id){return !!snapshot?.missions?.some(item=>Number(item.mission)===id&&item.solved)}
let activeCareer=null;window.genesisPickRole=async function(framework){show(false);const root=$('role-picker');$('career-training').hidden=true;root.hidden=false;root.replaceChildren(el('h2','Wybierz rolę zawodową'),el('p','Ładowanie katalogu…'));try{const response=await fetch(framework==='nice'?'./genesis-nice-official.json':'./genesis-ecsf-official.json');if(!response.ok)throw Error('Nie można pobrać katalogu');const data=await response.json();const roles=framework==='nice'?data.elements.filter(x=>x.element_type==='work_role').map(x=>({id:x.element_identifier,name:x.title,keys:[...new Set(data.relationships.filter(y=>y.source_element_identifier===x.element_identifier&&/^[TKS][0-9]+$/.test(y.dest_element_identifier)).map(y=>'nice:'+y.dest_element_identifier))]})):data.roles.map(x=>({id:x.id,name:x.title,keys:['tasks','knowledge','skills'].flatMap(k=>[...new Set(x[k])].map(v=>'ecsf:'+k+':'+v))}));const select=el('select');for(const r of roles){const o=el('option',r.name+' · '+r.id);o.value=r.id;select.append(o)}const start=el('button','ROZPOCZNIJ SZKOLENIE W TEJ ROLI');root.replaceChildren(el('h2',framework==='nice'?'NIST NICE — wybierz rolę':'ENISA ECSF — wybierz profil'),select,start);const saved=await assessmentRpc('agc_ctf_career',{p_action:'list',p_framework:framework});
const tiles=el('div',undefined,'career-element-grid');
if(saved.paths.length){
 const title=el('h3','Rozpoczęte ścieżki');
 root.insertBefore(title,select);
 root.insertBefore(tiles,select);
 root.insertBefore(el('h3','Wybierz ścieżkę'),select);
}
if(saved.paths.length){await loadStageMap();await refreshEarned()}
for(const id of saved.paths){
 const role=roles.find(item=>item.id===id);
 if(!role)continue;
 const tile=el('button');
 tile.type='button';
 tile.append(el('strong',role.name),el('small',id+' · Wznów ścieżkę'));
 const missions=pathMissions(role.keys);
 const percent=Math.round(role.keys.reduce((sum,key)=>sum+pct(key),0)/(role.keys.length||1));
 const meter=el('progress');meter.max=100;meter.value=percent;meter.setAttribute('aria-label','Opanowanie kompetencji');
 tile.append(el('span','Kompetencje · '+percent+'%'),meter,el('small',snapshot?'Zaliczone zadania · '+missions.filter(completedMission).length+' / '+missions.length:'Zadania ścieżki · '+missions.length));
 tile.style.display='grid';
 tile.style.textAlign='left';
 tile.onclick=()=>openRole(role,tile,'recommend');
 tiles.append(tile);
}
const route=new URLSearchParams(location.search);
 const resume=roles.find(item=>item.id===route.get('role')&&saved.paths.includes(item.id));
 if(resume)await openRole(resume,start,'recommend');
 start.onclick=()=>openRole(roles.find(item=>item.id===select.value),start,'save');
async function openRole(r,button,action){button.disabled=true;try{if(!r||!r.keys.length)throw Error('Brak elementów roli');const result=await assessmentRpc('agc_ctf_career',{p_action:action,p_framework:framework,p_role:r.id,p_elements:r.keys.map(k=>k.slice(framework.length+1))});activeCareer={framework,role:r.id,name:r.name,keys:r.keys,result,description:framework==='nice'?data.elements.find(x=>x.element_identifier===r.id)?.text:[data.roles.find(x=>x.id===r.id)?.mission,data.roles.find(x=>x.id===r.id)?.summary].filter(Boolean).join(' '),descriptions:framework==='nice'?new Map(data.elements.map(x=>['nice:'+x.element_identifier,x.text||x.title])):new Map()};const route=new URLSearchParams(location.search);
 if(route.get('role')===r.id&&/^\d+$/.test(route.get('chapter')||''))activeCareer.chapter=Number(route.get('chapter'));
 soloRoute({role:r.id,chapter:activeCareer.chapter==null?null:String(activeCareer.chapter)});
 root.hidden=true;await refreshEarned();renderCareer()}catch(e){root.append(el('p',e.message))}finally{button.disabled=false}}}catch(e){root.replaceChildren(el('p',e.message))}};
function renderCareer(){const root=$('career-training');if(!root||!activeCareer)return;const {name,keys,result}=activeCareer;root.hidden=false;root.replaceChildren(el('small',keys[0]?.startsWith('nice:')?'NIST NICE · Ścieżka zawodowa':'ENISA ECSF · Ścieżka zawodowa'),el('h2',name),el('p','Twoja ścieżka szkoleniowa · '+keys.filter(k=>pct(k)<100).length+' elementów do rozwinięcia'));const back=el('button','← Wybierz inną rolę');back.onclick=()=>{soloRoute({role:null,chapter:null,operation:null});root.hidden=true;activeCareer=null;window.genesisPickRole(keys[0]?.startsWith('ecsf:')?'ecsf':'nice')};const mappedCount=keys.filter(mapped).length;
root.append(el('p','Pokrycie programu: '+mappedCount+' z '+keys.length+' wymagań roli ma przypisane zadanie praktyczne · '+(keys.length-mappedCount)+' bez przypisania.'),back,el('h3','Zadania praktyczne ścieżki'));const missions=pathMissions(keys);
const next=missions.find(id=>!completedMission(id));
const grid=el('div',undefined,'chronicle-missions');
if(missions.length){
 const chapters=window.genesisCampaignChapters;
 const chapterOf=id=>Math.floor((id-1)/25);
 const selected=activeCareer.chapter??chapterOf(next??missions[0]);
 const layout=el('div',undefined,'chronicle-layout');
 const nav=el('nav',undefined,'chronicle-route');
 nav.setAttribute('aria-label','Moduły szkoleniowe ścieżki');
 const panel=el('section',undefined,'chronicle-panel');
 layout.append(nav,panel);root.append(layout);
 for(const index of new Set(missions.map(chapterOf))){
  const ids=missions.filter(id=>chapterOf(id)===index);
  const completed=ids.filter(completedMission).length;
  const button=el('button',undefined,'chronicle-chapter');button.type='button';
  button.disabled=completed===0&&next!==undefined&&index>chapterOf(next);
  button.dataset.state=button.disabled?'locked':'available';
  button.classList.toggle('active',index===selected);
  button.setAttribute('aria-pressed',String(index===selected));
  const title=chapters?.[index]?.[0]||'Moduł '+ (index+1);
  button.append(el('small','MODUŁ '+String(index+1).padStart(2,'0')),el('strong',title),el('span',(button.disabled?'🔒 · ':'')+completed+' / '+ids.length+' zadań ścieżki'));
  button.onclick=()=>{activeCareer.chapter=index;soloRoute({chapter:String(index)});renderCareer();root.querySelector('[aria-pressed="true"]')?.focus()};
  nav.append(button);
  if(index===selected)panel.append(el('h3',title),el('p',chapters?.[index]?.[1]||''),grid);
 }
for(const id of missions.filter(id=>chapterOf(id)===selected)){
 const solved=completedMission(id), locked=!solved&&id!==next;
 const op='OP '+String(id).padStart(3,'0');
 const card=el('button',undefined,'chronicle-node');card.type='button';card.disabled=locked;
 card.dataset.state=solved?'solved':locked?'locked':'ready';
 const customCover=window.GenesisOperationVisuals?.cover(id);
 const cover=customCover||el('img',undefined,'chronicle-art');cover.alt='';cover.loading='lazy';
 if(!customCover){
  cover.src='./assets/cyber-war/first-signal/op-'+String(id).padStart(3,'0')+'.webp';
  cover.onerror=()=>{cover.onerror=null;cover.src='./assets/arena2035/command.png'};
 }
 card.append(cover,el('small',op),el('strong',catalog[id]?.[0]||op),el('span',solved?'✓ Zaliczone · Powtórz':locked?'Zablokowane · najpierw OP '+String(next).padStart(3,'0'):'Rozpocznij zadanie'));
 const rating=el('div',undefined,'mission-difficulty');window.GenesisMissionDifficulty.render(rating,id);card.insertBefore(rating,card.lastChild);
 card.onclick=()=>window.genesisOpenMission(id,{role:activeCareer.role,framework:activeCareer.framework});
 grid.append(card);
}
}
if(!missions.length)root.append(el('p','Nie ma jeszcze zweryfikowanych zadań dla tej roli. Wybierz inną rolę lub wróć do pełnego szkolenia.'));const overview=el('details');overview.open=true;overview.append(el('summary','Postęp całej roli'));roleMeter(overview,keys.length,keys.reduce((s,k)=>s+pct(k)/100,0));root.append(overview);if(activeCareer.description)root.append(el('p',activeCareer.description));const filter=el('select');for(const [v,l] of [['all','Wszystkie kompetencje'],['missing','Do rozwinięcia'],['started','Rozpoczęte'],['done','100% potwierdzone']]){const o=el('option',l);o.value=v;filter.append(o)}const groups=el('div',undefined,'career-competency-groups');root.append(el('h3','Kompetencje wymagane w tej roli'),filter,groups);function drawGroups(){groups.replaceChildren();for(const [prefix,label] of (keys[0]?.startsWith('nice:')?[['nice:T','T — Tasks / Zadania'],['nice:K','K — Knowledge / Wiedza'],['nice:S','S — Skills / Umiejętności']]:[['ecsf:tasks:','Tasks / Zadania'],['ecsf:knowledge:','Knowledge / Wiedza'],['ecsf:skills:','Skills / Umiejętności']])){const all=keys.filter(k=>k.startsWith(prefix));const g=el('details');groupMeter(g,label,all);const list=el('div',undefined,'career-element-grid');let built=false;g.addEventListener('toggle',()=>{if(!g.open||built)return;built=true;for(const k of all.filter(k=>filter.value==='all'||filter.value==='missing'&&pct(k)<100||filter.value==='started'&&pct(k)>0&&pct(k)<100||filter.value==='done'&&pct(k)>=100)){const id=k.startsWith('nice:')?k.slice(5):k.slice(prefix.length);list.append(competencyCard(k,id,activeCareer.descriptions?.get(k)||id))}});g.append(list);groups.append(g)}}filter.onchange=drawGroups;drawGroups();root.scrollIntoView({block:'start'})}
function careerPath(d,keys,name,roleId){const section=el('section',undefined,'career-path');const framework=keys[0]?.split(':')[0]||'nice';const btn=el('button','WYBIERZ ROLĘ I ROZPOCZNIJ SZKOLENIE');btn.type='button';btn.onclick=async()=>{btn.disabled=true;try{const result=await assessmentRpc('agc_ctf_career',{p_action:'save',p_framework:framework,p_role:roleId,p_elements:keys.map(k=>k.slice(framework.length+1))});activeCareer={framework,role:roleId,name,keys,result};document.body.dataset.trainingView='career';show(false);renderCareer()}catch(e){section.append(el('p','Nie udało się otworzyć ścieżki: '+e.message))}finally{btn.disabled=false}};section.append(btn);d.append(section)}
document.addEventListener('genesis:mission-closed',()=>{if(activeCareer&&document.body.dataset.trainingView==='career')renderCareer()});
function roleDescription(d,...lines){const g=el('details',undefined,'role-description');g.append(el('summary','Opis roli zawodowej'));for(const line of lines)if(line)g.append(el('p',line));d.append(g)}
function renderOfficial(){passport('Paszport NIST','NICE 2.2.0',42,5410);const input=el('input');input.placeholder='Szukaj roli, kodu lub opisu';input.value=query;input.onchange=()=>{query=input.value;render()};const select=el('select');for(const [v,l] of [['all','Wszystkie'],['missing','Niepotwierdzone'],['done','Potwierdzone'],['next','Dostępne zadania'],['unmapped','Bez mapowania']]){const o=el('option',l);o.value=v;select.append(o)}select.value=filter;select.onchange=()=>{filter=select.value;render()};panel.append(input,select);const q=query.toLowerCase();
const roleKeys=new Set([...official.links.values()].flatMap(ids=>[...ids]));
const area=el('details',undefined,'skill-card');
area.append(el('summary','Kompetencje poza bezpośrednimi wymaganiami ról NICE'));
for(const id of new Set(stageMap.filter(r=>r.framework==='nice').map(r=>r.element_id))){
  const key='nice:'+id, text=official.index.get(id)?.text||id;
  if(roleKeys.has(id)||filter==='unmapped'||filter==='done'&&!pct(key)||filter==='missing'&&pct(key)>=100||q&&!(id+' '+text).toLowerCase().includes(q))continue;
  area.append(competencyCard(key,id,text));
}
if(area.childElementCount>1)panel.append(area);
for(const role of official.rs){const rid=role.element_identifier,name=role.title||role.name||role.element_name||rid;const ids=[...official.links.get(rid)].sort();const done=ids.reduce((n,id)=>n+pct('nice:'+id)/100,0);const label=id=>{const e=official.index.get(id);return e.description||e.statement||e.element_description||e.text||''};const match=(rid+' '+name).toLowerCase().includes(q);if(!match&&!ids.some(id=>(id+' '+label(id)).toLowerCase().includes(q)))continue;if(filter==='done'&&!done||filter==='next'&&!ids.some(id=>mapped('nice:'+id)))continue;const d=el('details',undefined,'skill-card');d.append(el('summary',rid+' — '+name+' · '+done.toFixed(2)+'/'+ids.length+' · '+(100*done/ids.length).toFixed(1)+'% zaliczonych TKS'));roleMeter(d,ids.length,done);careerPath(d,ids.map(id=>'nice:'+id),name,rid);roleDescription(d,official.categories.get(rid),role.text);for(const k of ['T','K','S']){const g=el('details');const all=ids.filter(id=>id.startsWith(k));const completed=all.reduce((n,id)=>n+pct('nice:'+id)/100,0);groupMeter(g,k+' — '+({T:'Zadania',K:'Wiedza',S:'Umiejętności'}[k]),all.map(id=>'nice:'+id));for(const id of all){const has=earned.has('nice:'+id);if(filter==='done'&&!has||filter==='missing'&&has||filter==='unmapped'&&mapped('nice:'+id)||filter==='next'&&!mapped('nice:'+id))continue;if(!match&&!(id+' '+label(id)).toLowerCase().includes(q))continue;g.append(competencyCard('nice:'+id,id,label(id)));}d.append(g)}panel.append(d)}source(panel,'Oficjalne źródło NIST','https://www.nist.gov/itl/applied-cybersecurity/nice/nice-framework-resource-center/nice-framework-current-versions')}
let ecsf=null,ecsfPending=false,ecsfError='';
function loadEcsf(){if(ecsf||ecsfPending)return;ecsfPending=true;fetch('./genesis-ecsf-official.json',{cache:'no-cache'}).then(r=>{if(!r.ok)throw Error('HTTP '+r.status);return r.json()}).then(d=>{if(!Array.isArray(d.roles)||d.roles.length!==12||new Set(d.roles.map(r=>r.id)).size!==12||d.roles.some(r=>!r.title||!['tasks','knowledge','skills'].every(k=>Array.isArray(r[k])&&r[k].length&&r[k].every(x=>typeof x==='string'&&x.trim()))))throw Error('Niekompletny katalog ECSF');ecsf=d}).catch(e=>ecsfError=e.message).finally(()=>{ecsfPending=false;if(view==='enisa')render()})}
function renderEcsf(){panel.replaceChildren(el('h2','ENISA ECSF — katalog kompetencji'),el('p','Postęp treningowy, nie certyfikacja.'));source(panel,'Oficjalne źródło ENISA','https://www.enisa.europa.eu/publications/european-cybersecurity-skills-framework-role-profiles');if(!ecsf){panel.append(el('p',ecsfPending?'Ładowanie katalogu…':'Pełny katalog oczekuje na import oficjalnego dokumentu. '+ecsfError));for(const name of Object.values(profiles))panel.append(el('p',name));return}passport('Paszport ENISA','ECSF v1',12,ecsf.roles.reduce((n,r)=>n+['tasks','knowledge','skills'].reduce((s,k)=>s+new Set(r[k]).size,0),0));source(panel,'Źródło ENISA','https://www.enisa.europa.eu/publications/european-cybersecurity-skills-framework-role-profiles');const input=el('input');input.value=query;input.placeholder='Szukaj roli lub kompetencji';input.onchange=()=>{query=input.value;render()};const sel=el('select');for(const [v,l] of [['all','Wszystkie'],['missing','Niepotwierdzone'],['done','Potwierdzone'],['next','Dostępne zadania'],['unmapped','Bez mapowania']]){const o=el('option',l);o.value=v;sel.append(o)}sel.value=filter;sel.onchange=()=>{filter=sel.value;render()};panel.append(input,sel);for(const r of ecsf.roles){const q=query.toLowerCase(),match=(r.title+' '+(r.eCompetences||[]).map(x=>x.id+' '+(ecsf.eCompetences?.[x.id]?.text||'')).join(' ')).toLowerCase().includes(q),keys=['tasks','knowledge','skills'];if(!match&&!keys.some(k=>r[k].some(x=>x.toLowerCase().includes(q))))continue;const d=el('details',undefined,'skill-card');const total=keys.reduce((n,k)=>n+new Set(r[k]).size,0);const done=keys.reduce((n,k)=>n+[...new Set(r[k])].reduce((s,x)=>s+pct('ecsf:'+k+':'+x)/100,0),0);if(filter==='done'&&!done||filter==='next'&&!keys.some(k=>r[k].some(x=>mapped('ecsf:'+k+':'+x))))continue;d.append(el('summary',r.title+' · '+(100*done/total).toFixed(2)+'% szkoleniowo'));roleMeter(d,total,done);careerPath(d,keys.flatMap(k=>[...new Set(r[k])].map(x=>'ecsf:'+k+':'+x)),r.title,r.id);roleDescription(d,r.mission,r.summary);for(const [label,items] of [['Produkty pracy',r.deliverables||[]],['Kompetencje e-CF',(Array.isArray(r.eCompetences)?r.eCompetences:Object.entries(r.eCompetences||{}).map(([id,level])=>({id,level}))).map(x=>typeof x==='string'?x:x.id+' — '+(ecsf.eCompetences?.[x.id]?.text||'Nazwa niedostępna')+' · wymagany poziom '+x.level+' · niepotwierdzony')]]){const g=el('details');g.append(el('summary',label+' · '+items.length));for(const x of items)g.append(el('p',x));d.append(g)}for(const k of keys){const g=el('details'),items=[...new Set(r[k])];groupMeter(g,({tasks:'T — Zadania',knowledge:'K — Wiedza',skills:'S — Umiejętności'})[k],items.map(x=>'ecsf:'+k+':'+x));for(const x of items)if((match||x.toLowerCase().includes(q))&&(filter!=='done'||pct('ecsf:'+k+':'+x)>0)&&(filter!=='next'||mapped('ecsf:'+k+':'+x))&&(filter!=='unmapped'||!mapped('ecsf:'+k+':'+x)))g.append(competencyCard('ecsf:'+k+':'+x,({tasks:'TASK',knowledge:'KNOWLEDGE',skills:'SKILL'})[k],x));d.append(g)}panel.append(d)}}
function render(){panel.dataset.passport=view;if(view==='enisa'){renderEcsf();return}if(view==='nice'&&official){renderOfficial();return}panel.replaceChildren(el('h2','NIST NICE — pełny katalog'),el('p',officialPending?'Ładowanie katalogu…':'Katalog niedostępny: '+officialError));const retry=el('button','Ponów ładowanie');retry.onclick=loadOfficial;panel.append(retry)} 
function show(on){if(on&&$('career-training'))$('career-training').hidden=true;if(on&&$('role-picker'))$('role-picker').hidden=true;const was=!!view;view=on;panel.hidden=!on;for(const [button,key] of [[tab,'nice'],[enisa,'enisa']]){button.classList.toggle('active',on===key);button.setAttribute('aria-pressed',String(on===key))}for(const id of ['campaign-map','missions','progress-dashboard','categories','specialist-workbench','lab']){const x=$(id);if(!x)continue;if(on&&!was){x.dataset.competencyDisplay=x.style.display;x.style.display='none'}else if(!on&&'competencyDisplay'in x.dataset){x.style.display=x.dataset.competencyDisplay;delete x.dataset.competencyDisplay}}if(on==='nice')loadOfficial();if(on==='enisa')loadEcsf();if(on){render();refreshEarned()}}
tab.addEventListener('click',()=>show(view==='nice'?false:'nice'));enisa.addEventListener('click',()=>show(view==='enisa'?false:'enisa'));for(const id of ['campaign','arena'])$(id).addEventListener('click',()=>{if(view)show(false)});
function receive(s){if(s&&!s.arena&&s.loaded)snapshot=s;if(view)render();if(activeCareer&&!$('career-training').hidden)renderCareer()}
document.addEventListener('genesis:progress',e=>receive(e.detail));receive(window.genesisProgressSnapshot);
document.addEventListener('genesis:mission',e=>{const c=!e.detail.arena&&catalog[Number(e.detail.mission)];detail.hidden=!c;detail.replaceChildren();if(!c)return;if(view)show(false);missionAssessment(Number(e.detail.mission),e.detail.files)});
})();
