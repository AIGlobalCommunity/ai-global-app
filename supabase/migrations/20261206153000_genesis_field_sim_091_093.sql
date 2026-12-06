create function agc_ctf_private.field_sim_case(m integer, secret text) returns jsonb
language plpgsql immutable strict set search_path='' as $$
declare h bytea:=sha256(convert_to(secret||':field-sim:'||m,'UTF8')); tag text:=upper(substr(encode(h,'hex'),1,12));
 st int;i int;k int;a int;b int;c int;rot int;u int;v int;n int;w int;ids text[];sel text[];ans text;rule text;reference text;result jsonb:='{}';packet jsonb;board jsonb;cards jsonb;answers text[]:='{}'; names text[];codes text[];vals int[];origin text;copy_ text;digest text;raw bytea;flag1 boolean;flag2 boolean;flag3 boolean;risk int;limit_ int;word text;offset_ int;length_ int;best int;orders text[];
begin
 if m not between 91 and 93 then raise exception 'Unsupported field sim';end if;
 for st in 1..4 loop
 a:=get_byte(h,st);b:=get_byte(h,st+4);c:=get_byte(h,st+8);rot:=get_byte(h,st+12)%6;ids:='{}';sel:='{}';packet:='{}';cards:='[]';ans:=null;
 for i in 1..6 loop ids[i]:='F'||tag||'-'||st||'-'||i;end loop;
 case 10*m+st
 when 911 then
  -- Rotate evidence roles across actual grid positions; two independent scope conditions.
  u:=1+a%3;v:=2+b%3;
  for i in 1..6 loop
   k:=1+(i+rot-1)%6;
   cards:=cards||jsonb_build_array(jsonb_build_object('id',ids[i],'name',(array['Dysk serwera','Nośnik wymienny','Rejestrator zdarzeń','Laptop gościa','Zapasowy monitor','Dokument innej sprawy'])[k],'x',(i-1)%3,'y',(i-1)/3,'zone',case when k in(1,2,3,5) then 'A' else 'B' end,'asset',case when k<=3 then 'INC-'||tag else 'OTHER' end,'condition',(array['OFF','OFF','ON','ON','OFF','PAPER'])[k]));
   if k<=3 then sel:=array_append(sel,ids[i]);end if;
  end loop;
  board:=jsonb_build_object('kind','scene','cards',cards,'scope','INC-'||tag,'zone','A','case',ids[6]);
  reference:='Fikcyjny mandat obejmuje wyłącznie powiązane z incydentem zasoby strefy A. Najpierw udokumentuj stan, nie dotykaj pozostałych obiektów. Zaznacz właściwe stanowiska na planie pomieszczenia. Włączony rejestrator wymaga konsultacji przed zmianą zasilania.';
  rule:='CASE|ID,ID,ID (rosnąco)|DOCUMENT_FIRST.';
  ans:=ids[6]||'|'||array_to_string(sel,',')||'|DOCUMENT_FIRST';
 when 912 then
  -- Order constrained by dependency graph; deterministic ordering of two independent actions by code.
  names:=array['PHOTO','LABEL','ISOLATE','SEAL','LOG','TRANSFER'];
  codes:=array['','PHOTO','PHOTO','LABEL+ISOLATE','SEAL','LOG'];
  -- In this lab isolate means an approved physical barrier, not network or power manipulation.
  for i in 1..6 loop
   k:=1+(i+rot-1)%6;
   cards:=cards||jsonb_build_array(jsonb_build_object('id',ids[i],'action',names[k],'requires',codes[k],'description',(array['Zdjęcie stanu bez dotykania','Oznaczenie przedmiotu','Ustawienie bariery wokół miejsca','Zamknięcie opakowania dowodu wyłączonego','Wpis do rejestru','Przekazanie uprawnionemu odbiorcy'])[k]));
   sel[k]:=ids[i];
  end loop;
  board:=jsonb_build_object('kind','sequence','cards',cards,'case',ids[6]);
  reference:='Ćwiczenie dla wyłączonego nośnika; izolacja oznacza barierę fizyczną, nie zmianę stanu urządzenia. Ułóż działania zgodnie z zależnościami. Jeżeli dwie czynności są równocześnie dostępne, pierwsza jest ta o alfabetycznie wcześniejszym kodzie działania.';
  rule:='CASE|ID,ID,ID,ID,ID,ID w kolejności wykonania.';
  ans:=ids[6]||'|'||array_to_string(array[sel[1],sel[3],sel[2],sel[4],sel[5],sel[6]],',');
 when 913 then
  -- Sandbox model of state changes, not operational acquisition instructions.
  u:=a%2;v:=1+b%3;n:=20+c%40;
  board:=jsonb_build_object('kind','volatile','case',ids[1],'powered',true,'volatile',n,'persistent',100+v*20,'authorised',u=1,'policy','Włączony system: zachowaj stan; w razie zgody zgłoś potrzebę pozyskania danych ulotnych przez specjalistę. Bez zgody wstrzymaj działania. Nie wyłączaj ani nie zmieniaj konfiguracji.');
  reference:='Model dydaktyczny: wyłączenie zasilania usuwa wszystkie jednostki pamięci ulotnej, ale nie usuwa automatycznie danych trwałych. Symuluj oba stany. Nie wykonuj czynności na prawdziwym urządzeniu. Wybierz decyzję zgodną z mandatem: REQUEST_SPECIALIST gdy zgoda istnieje, HOLD gdy jej brak.';
  rule:='CASE|LICZBA_UTRACONYCH_JEDNOSTEK_PO_WYŁĄCZENIU|REQUEST_SPECIALIST lub HOLD.';
  ans:=ids[1]||'|'||n||'|'||case when u=1 then 'REQUEST_SPECIALIST' else 'HOLD' end;
 when 914 then
  origin:='SEAL-'||tag;u:=1+a%4;
  for i in 1..4 loop
   k:=1+(i+rot-1)%4;
   cards:=cards||jsonb_build_array(jsonb_build_object('id',ids[i],'time',10+k*5,'from',(array['COLLECTOR','VAULT','REVIEWER','VAULT'])[k],'to',(array['VAULT','REVIEWER','VAULT','ARCHIVE'])[k],'seal',case when k=u then 'SEAL-UNMATCHED' else origin end,'signed',true));
   if k=u then ans:=ids[6]||'|'||ids[i]||'|QUARANTINE';end if;
  end loop;
  board:=jsonb_build_object('kind','custody','cards',cards,'seal',origin,'case',ids[6]);
  reference:='Odtwórz chronologiczny łańcuch przekazań. Każde przekazanie musi mieć ciągłość odbiorcy i nadawcy, podpis oraz zgodny identyfikator plomby. Jeden wpis wykazuje niezgodność plomby. Nie poprawiaj wpisu wstecz; zgłoś kwarantannę.';
  rule:='CASE|ID pierwszej niezgodności|QUARANTINE.';
 when 921,923 then
  -- Entirely fictional internal workflow; not a legal determination.
  flag1:=get_byte(h,0)%2=1;flag2:=get_byte(h,1)%2=1;flag3:=get_byte(h,2)%2=1;
  if st=3 then flag1:=not flag1;end if;
  board:=jsonb_build_object('kind','triage','case',ids[1],'confirmed',flag1,'restricted',flag2,'impact',flag3,'revision',case when st=1 then 'R1' else 'R2' end,'notice',case when st=1 then 'Pierwotna odprawa' else 'Niezależna kontrola zmieniła status potwierdzenia. Oceń nową wersję od początku.' end);
  reference:='Wyłącznie fikcyjna procedura GENESIS, nie przepisy prawa: jeżeli brak potwierdzenia, INVESTIGATE; jeżeli zdarzenie potwierdzone i dotyczy chronionego zakresu, REFER_REVIEW (przekazanie do specjalisty ds. zgodności); jeżeli potwierdzone, nie dotyczy zakresu chronionego, lecz wpływ jest istotny, ESCALATE_SOC; w pozostałym przypadku RECORD. Żaden wynik nie stwierdza naruszenia prawa.';
  rule:='CASE|DECYZJA|REASON (UNCONFIRMED, RESTRICTED, IMPACT, ROUTINE).';
  ans:=ids[1]||'|'||case when not flag1 then 'INVESTIGATE|UNCONFIRMED' when flag2 then 'REFER_REVIEW|RESTRICTED' when flag3 then 'ESCALATE_SOC|IMPACT' else 'RECORD|ROUTINE' end;
 when 922 then
  -- Risk matrix uses explicitly fictional scoring scale. Two candidate controls, non-additive.
  u:=3+a%3;v:=3+b%3;limit_:=6+c%3;
  cards:=jsonb_build_array(jsonb_build_object('id',ids[1],'name','Kontrola A','likelihood',1,'impact',v,'cost',4+a%3),jsonb_build_object('id',ids[2],'name','Kontrola B','likelihood',u,'impact',1,'cost',7+b%3),jsonb_build_object('id',ids[3],'name','Kontrola C','likelihood',u,'impact',v,'cost',1));
  board:=jsonb_build_object('kind','risk','case',ids[6],'likelihood',u,'impact',v,'limit',limit_,'cards',cards);
  reference:='Fikcyjna macierz 1–5: ryzyko = prawdopodobieństwo × skutek. Wybierz jedną kontrolę, która sprowadza ryzyko do progu lub poniżej, przy najmniejszym koszcie. Nie sumuj redukcji. Zgoda na ryzyko wymaga uprawnionego decydenta; raport jest rekomendacją.';
  rule:='CASE|ID kontroli|RYZYKO_REZYDUALNE|RECOMMEND.';
  ans:=ids[6]||'|'||ids[1]||'|'||v||'|RECOMMEND';
 when 924 then
  -- Construct after-action chain from independent source evidence, no legal factual assertions.
  n:=a%12;names:=array['Obserwacja alarmu','Niezależna weryfikacja','Decyzja dyżurnego','Kontrola skutku','Hipoteza o sprawcy','Niepotwierdzony komentarz'];
  for i in 1..6 loop
   k:=1+(i+rot-1)%6;
   cards:=cards||jsonb_build_array(jsonb_build_object('id',ids[i],'name',names[k],'minute',n+5*k,'source',case when k<=4 then 'VERIFIED' else 'UNVERIFIED' end,'type',case when k<=4 then 'FACT' else 'OPINION' end));if k<=4 then sel[k]:=ids[i];end if;
  end loop;
  board:=jsonb_build_object('kind','report','cards',cards,'case',ids[6]);
  reference:='Zbuduj chronologiczny raport po incydencie: obserwacja, niezależna weryfikacja, decyzja i pomiar skutku. Uwzględnij wyłącznie zweryfikowane fakty. Nie przypisuj sprawcy na podstawie opinii.';
  rule:='CASE|ID,ID,ID,ID w kolejności czasowej|FACTS_ONLY.';
  ans:=ids[6]||'|'||array_to_string(sel,',')||'|FACTS_ONLY';
 when 931 then
  -- Choose virtual dock configuration; no real device access.
  u:=1+a%3;v:=1+b%3;
  cards:=jsonb_build_array(jsonb_build_object('name','SOURCE','options',jsonb_build_array('A','B','C'),'serial','SRC-'||u),jsonb_build_object('name','TARGET','options',jsonb_build_array('A','B','C'),'serial','DST-'||v),jsonb_build_object('name','MODE','options',jsonb_build_array('RO','RW'),'serial','READ_ONLY'));
  board:=jsonb_build_object('kind','dock','case',ids[1],'cards',cards,'source',chr(64+u),'target',chr(64+v),'sourceCapacity',128+a%64,'targetCapacity',256+b%64);
  reference:='Wirtualne stanowisko z niezależnymi bankami SOURCE i TARGET. Zgodnie z kartą sprawy dobierz port źródła i cel o wystarczającej pojemności. Źródło wyłącznie RO; banki portów są niezależne, więc takie same litery nie oznaczają tego samego urządzenia.';
  rule:='CASE|PORT_SOURCE|PORT_TARGET|RO.';
  ans:=ids[1]||'|'||chr(64+u)||'|'||chr(64+v)||'|RO';
 when 932 then
  names:=array['USB','SD','OPTICAL','HDD'];codes:=array['USB-MASS','SD-CARD','ISO9660','ATA-DISK'];
  for i in 1..4 loop
   k:=1+(i+rot-1)%4;
   cards:=cards||jsonb_build_array(jsonb_build_object('id',ids[i],'connector',names[k],'metadata',codes[k],'capacity',(array[32,64,4,512])[k]+a%3,'serial','MEDIA-'||tag||'-'||k));
   sel[k]:=ids[i];
  end loop;
  board:=jsonb_build_object('kind','media','cards',cards,'case',ids[6],'requested',jsonb_build_array(codes[2],codes[3],codes[4]));
  reference:='Rozpoznaj trzy źródła według metadanych i interfejsu: SD-CARD (karta SD), ISO9660 (nośnik optyczny), ATA-DISK (dysk ATA). To etykiety modelu dydaktycznego; nie dowodzą rzeczywistej zawartości nośnika. USB-MASS nie należy do zlecenia.';
  rule:='CASE|ID_SD|ID_OPTICAL|ID_ATA.';
  ans:=ids[6]||'|'||sel[2]||'|'||sel[3]||'|'||sel[4];
 when 933 then
  -- Simulated independent write-blocker challenge using a disposable canary, never an actual source.
  u:=a%2;origin:='CANARY/'||tag||'/'||b;copy_:=case when u=1 then origin else origin||'/CHANGED' end;
  packet:=jsonb_build_object('/evidence/canary-before.txt',origin,'/evidence/canary-after.txt',copy_);
  board:=jsonb_build_object('kind','writecheck','case',ids[1],'reportedMode','RO','before','/evidence/canary-before.txt','after','/evidence/canary-after.txt','test','Niezależna próba na jednorazowym nośniku testowym.');
  reference:='Nie testuj zapisu na właściwym dowodzie. W modelu dostępne są wyłącznie wyniki kontrolne jednorazowego nośnika. Porównaj rzeczywiste skróty. Jeżeli uległ zmianie, blokada nie spełnia testu i decyzja HOLD; przy zgodności PASS_TEST (nie certyfikat całego urządzenia).';
  rule:='CASE|SHA256_PO_PRÓBIE|HOLD lub PASS_TEST.';
  ans:=ids[1]||'|'||encode(sha256(convert_to(copy_,'UTF8')),'hex')||'|'||case when u=1 then 'PASS_TEST' else 'HOLD' end;
 when 934 then
  -- Byte range from a synthetic 32-byte image. Report raw hex, not computed for learner.
  raw:=h;origin:=encode(raw,'hex');offset_:=2+a%12;length_:=4+b%6;
  packet:=jsonb_build_object('/evidence/disk-sample.hex',origin);
  board:=jsonb_build_object('kind','range','case',ids[1],'hex',origin,'size',32,'offset',offset_,'length',length_);
  reference:='Odczytaj wyłącznie zlecony zakres modelu obrazu. Offset liczony od 0, długość w bajtach. Zaznacz zakres na planszy i porównaj odczyt z plikiem w konsoli. Nie modyfikuj danych.';
  rule:='CASE|OFFSET|LICZBA_BAJTÓW|HEX (bez spacji, małe litery).';
  ans:=ids[1]||'|'||offset_||'|'||length_||'|'||encode(substring(raw from offset_+1 for length_),'hex');
 end case;
 if ans is null or ans='' then raise exception 'Missing field sim answer %/%',m,st;end if;
 packet:=packet||jsonb_build_object('/evidence/field-'||st||'.json',board::text,'/evidence/brief-'||st||'.txt',rule,'/evidence/'||st||'-reference.txt',reference);
 result:=result||jsonb_build_object(case when st=1 then 'files' else 'stage'||st end,packet);answers:=array_append(answers,ans);
 end loop;
 return result||jsonb_build_object('answers',answers,'review','Przeanalizuj stan i zakres uprawnień, niezależnie zweryfikuj dane. Raporty: '||array_to_string(answers,' → '));
end $$;
revoke all on function agc_ctf_private.field_sim_case(integer,text) from public,anon,authenticated;
do $wire$ declare r record; target regprocedure; def text; begin
for r in select * from(values ('console_case','if m between 88 and 90 then','if m between 91 and 93 then return agc_ctf_private.field_sim_case(m,secret);end if; if m between 88 and 90 then'),
('shadow_case','between 44 and 90','between 44 and 93'),
('agc_ctf','between 13 and 90','between 13 and 93'),
('agc_ctf','between 26 and 90','between 26 and 93'),
('agc_ctf','between 76 and 90','between 76 and 93'),
('agc_ctf_help','between 26 and 90','between 26 and 93'),
('agc_ctf_operation_stage','between 13 and 90','between 13 and 93'),
('agc_ctf_operation_stage','88,89,90 then','88,89,90,91,92,93 then'),
('agc_ctf_operation_stage','between 76 and 90','between 76 and 93'),
('agc_ctf_stage_catalog','between 2 and 90','between 2 and 93'),
('agc_ctf_foundation_report','between 1 and 90','between 1 and 93'),
('record_assessment_stage','between 1 and 90','between 1 and 93'),
('campaign_score','between 76 and 90','between 76 and 93'),
('agc_ctf_help','when 88 then (array[','when 91 then (array[''Sprawdź strefę i identyfikator sprawy.'',''Ułóż zależności przed transferem.'',''Rozróżnij pamięć ulotną i trwałą.'',''Porównaj plombę w chronologii.''])[lvl] when 92 then (array[''To fikcyjna procedura, nie prawo.'',''Porównaj koszt i iloczyn ryzyka.'',''Ponownie przejdź drzewo po aktualizacji.'',''Oddziel fakty od opinii.''])[lvl] when 93 then (array[''Źródło RO, cel ma wystarczającą pojemność.'',''Sprawdź metadane interfejsu.'',''Porównaj skróty próbki kontrolnej.'',''Offset od zera, długość w bajtach.''])[lvl] when 88 then (array[')) p(fn,old,new) loop
select oid::regprocedure into strict target from pg_proc where pronamespace='agc_ctf_private'::regnamespace and proname=r.fn;
def:=pg_get_functiondef(target);if strpos(def,r.old)=0 then raise exception 'Unexpected definition of %: %',target,r.old;end if;execute replace(def,r.old,r.new);
end loop;end $wire$;
insert into agc_ctf_private.operation_catalog(mission,title,difficulty,ready) values (91,'Scene Sentinel',9,false),(92,'Escalation Chamber',9,false),(93,'Imaging Dock',9,false);
insert into agc_ctf_private.nice_statement_220 values ('T2055','Collect physical evidence of cyber intrusion incidents, investigations, and operations'),('T1542','Document original condition of digital evidence'),('S0607','Skill in collecting digital evidence'),('K1153','Knowledge of digital evidence handling principles and practices'),('K0804','Knowledge of persistent data principles and practices'),('T1325','Document digital evidence'),('K0946','Knowledge of incident reporting policies and procedures'),('T1014','Determine if security incidents require legal action'),('T1933','Determine if system security risks are acceptable'),('K1208','Knowledge of risk acceptance and documentation'),('T1332','Produce incident findings reports'),('S0731','Skill in producing after-action reports'),('T1282','Prepare digital media for imaging'),('T1490','Prepare cyber defense toolkits'),('S0603','Skill in identifying forensics data in diverse media'),('K1055','Knowledge of digital forensics principles and practices'),('S0589','Skill in preserving digital evidence integrity'),('S0604','Skill in extracting forensics data in diverse media'),('K1163','Knowledge of forensic image processing tools and techniques') on conflict do nothing;
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (91,1,'nice','T2055','scene-sentinel-1',1,10,9),
(91,1,'nice','T1542','scene-sentinel-1',1,10,9),
(91,1,'ecsf','tasks:Inspect environments for evidence of unauthorised and unlawful actions','scene-sentinel-1',1,10,9),
(91,2,'nice','S0607','scene-sentinel-2',1,10,9),
(91,2,'nice','K1153','scene-sentinel-2',1,10,9),
(91,2,'ecsf','tasks:Preserve and protect digital evidence and make it available to authorised stakeholders','scene-sentinel-2',1,10,9),
(91,3,'nice','K0804','scene-sentinel-3',1,10,9),
(91,3,'nice','K1153','scene-sentinel-3',1,10,9),
(91,3,'ecsf','knowledge:Digital forensics recommendations and best practices','scene-sentinel-3',1,10,9),
(91,4,'nice','T1325','scene-sentinel-4',1,10,9),
(91,4,'nice','T1542','scene-sentinel-4',1,10,9),
(91,4,'ecsf','tasks:Systematically and deterministic document, report and present digital forensic analysis findings and results','scene-sentinel-4',1,10,9),
(92,1,'nice','K0946','escalation-chamber-1',1,10,9),
(92,1,'nice','T1014','escalation-chamber-1',1,10,9),
(92,1,'ecsf','tasks:Develop, implement and assess procedures related to incident handling','escalation-chamber-1',1,10,9),
(92,2,'nice','T1933','escalation-chamber-2',1,10,9),
(92,2,'nice','K1208','escalation-chamber-2',1,10,9),
(92,2,'ecsf','tasks:Ensure that all cybersecurity risks remain at an acceptable level for the organisation''s assets','escalation-chamber-2',1,10,9),
(92,3,'nice','T1332','escalation-chamber-3',1,10,9),
(92,3,'nice','K0946','escalation-chamber-3',1,10,9),
(92,3,'ecsf','tasks:Document incident results analysis and incident handling actions','escalation-chamber-3',1,10,9),
(92,4,'nice','S0731','escalation-chamber-4',1,10,9),
(92,4,'nice','T1332','escalation-chamber-4',1,10,9),
(92,4,'ecsf','tasks:Document incident results analysis and incident handling actions','escalation-chamber-4',1,10,9),
(93,1,'nice','T1282','imaging-dock-1',1,10,9),
(93,1,'nice','T1490','imaging-dock-1',1,10,9),
(93,1,'ecsf','tasks:Select and customise forensics testing, analysing and reporting techniques','imaging-dock-1',1,10,9),
(93,2,'nice','S0603','imaging-dock-2',1,10,9),
(93,2,'nice','K1055','imaging-dock-2',1,10,9),
(93,2,'ecsf','tasks:Identify, recover, extract, document and analyse digital evidence','imaging-dock-2',1,10,9),
(93,3,'nice','T1282','imaging-dock-3',1,10,9),
(93,3,'nice','S0589','imaging-dock-3',1,10,9),
(93,3,'ecsf','tasks:Preserve and protect digital evidence and make it available to authorised stakeholders','imaging-dock-3',1,10,9),
(93,4,'nice','S0604','imaging-dock-4',1,10,9),
(93,4,'nice','K1163','imaging-dock-4',1,10,9),
(93,4,'ecsf','tasks:Identify, recover, extract, document and analyse digital evidence','imaging-dock-4',1,10,9);
do $test$ declare m int;i int;st int;x jsonb;y jsonb;a jsonb;b jsonb;
begin for m in 91..93 loop for i in 1..128 loop
x:=agc_ctf_private.field_sim_case(m,'qa-'||i);y:=agc_ctf_private.field_sim_case(m,'other-'||i);
if jsonb_array_length(x->'answers')<>4 then raise exception 'Stage count';end if;a:=x->'files';
for st in 2..4 loop b:=x->('stage'||st);if b is null or exists(select 1 from jsonb_object_keys(b) k where a?k) then raise exception 'Stage overlap';end if;a:=a||b;end loop;
for st in 0..3 loop if x->'answers'->>st=y->'answers'->>st then raise exception 'Cross identity collision';end if;end loop;
end loop;end loop;end $test$;