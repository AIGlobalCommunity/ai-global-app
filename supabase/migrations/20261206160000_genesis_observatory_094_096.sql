-- Synthetic defensive training only. No executable malware or live network.
create function agc_ctf_private.observatory_case(m integer, secret text) returns jsonb
language plpgsql immutable strict set search_path='' as $$
declare h bytea:=sha256(convert_to(secret||':observatory:'||m,'UTF8')); tag text:=upper(substr(encode(h,'hex'),1,12));
 st int;i int;k int;a int;b int;c int;rot int;u int;v int;n int;w int;ids text[];sel text[];ans text;rule text;reference text;result jsonb:='{}';packet jsonb;board jsonb;cards jsonb;answers text[]:='{}';names text[];codes text[];vals int[];origin text;copy_ text;digest text;raw bytea;sig text;alternate text;near_ text;prefix text;patterns text[];p int;good int;bad int;which_ int;filetext text;time_ int;sid text;src text;dst text;payload text;baseline int;limit_ int;truth boolean;state_ text;
begin
 if m not between 94 and 96 then raise exception 'Unsupported observatory';end if;
 -- Shared signatures are harmless text markers, not real malware signatures.
 sig:='ZX-'||substr(tag,1,6)||'-Q';near_:='ZX-'||substr(tag,1,6)||'-R';prefix:='ZX-'||substr(tag,1,3);
 for st in 1..4 loop
 a:=get_byte(h,st);b:=get_byte(h,st+4);c:=get_byte(h,st+8);rot:=get_byte(h,st+12)%6;ids:='{}';sel:='{}';packet:='{}';cards:='[]';ans:=null;
 for i in 1..8 loop ids[i]:='O'||tag||'-'||st||'-'||i;end loop;
 case 10*m+st
 when 941 then
  -- Three candidate rules on six labelled calibration samples.
  u:=1+a%3;patterns:=array[prefix,sig,near_];
  for i in 1..3 loop k:=1+(i+u-2)%3;cards:=cards||jsonb_build_array(jsonb_build_object('id',ids[i],'pattern',patterns[k]));if k=2 then ans:=ids[8]||'|'||ids[i]||'|2|0';end if;end loop;
  board:=jsonb_build_object('kind','calibrate','case',ids[8],'cards',cards,'samples',jsonb_build_array(jsonb_build_object('text','header:'||sig||':end','label','ALERT'),jsonb_build_object('text','data:'||sig,'label','ALERT'),jsonb_build_object('text','note:'||near_,'label','CLEAN'),jsonb_build_object('text',prefix||'-NOTE','label','CLEAN'),jsonb_build_object('text','ordinary-'||tag,'label','CLEAN'),jsonb_build_object('text','archive:'||near_,'label','CLEAN')));
  reference:='Syntetyczny detektor dopasowuje dokładny, rozróżniający wielkość liter fragment tekstu. ALERT to oczekiwany pozytywny wynik kalibracji, CLEAN to kontrola ujemna. Dobierz jedną regułę, która rozpoznaje oba ALERT bez fałszywego alarmu. Nie są to sygnatury rzeczywistych wirusów.';
  rule:='CASE|ID_REGUŁY|TP|FP.';
 when 942 then
  u:=1+a%6;v:=1+(u+b%5)%6;
  for i in 1..6 loop
   filetext:='SAMPLE/'||tag||'/'||i||'/'||case when i in(u,v) then sig else case when i%2=0 then near_ else 'NORMAL' end end;
   packet:=packet||jsonb_build_object('/evidence/'||ids[i]||'.txt',filetext);
   cards:=cards||jsonb_build_array(jsonb_build_object('id',ids[i],'path','/evidence/'||ids[i]||'.txt','size',octet_length(filetext)));
   if i in(u,v) then sel:=array_append(sel,ids[i]);end if;
  end loop;
  board:=jsonb_build_object('kind','scanner','case',ids[8],'cards',cards,'pattern',sig);
  reference:='W ślepej próbie zbadaj wszystkie sześć nieszkodliwych plików tekstowych. Użyj skalibrowanego dopasowania, sprawdź materiał w konsoli. Trafienie wymaga izolacji kopii do dalszej analizy; brak trafienia nie jest dowodem bezpieczeństwa.';
  rule:='CASE|ID,ID (rosnąco)|REVIEW_HITS.';
  ans:=ids[8]||'|'||array_to_string(sel,',')||'|REVIEW_HITS';
 when 943 then
  raw:=h;origin:=encode(raw,'hex');u:=2+a%15;v:=4+b%6;
  packet:=jsonb_build_object('/evidence/carrier.hex',origin);
  board:=jsonb_build_object('kind','extract','case',ids[8],'hex',origin,'offset',u,'length',v,'size',32);
  reference:='Nośnik jest modelem 32 bajtów. Wydobądź zlecony fragment, offset od zera i długość w bajtach. Wybierz zakres na siatce, nie zmieniaj źródła. HEX jest reprezentacją bajtów, nie rzeczywistym plikiem binarnym.';
  rule:='CASE|OFFSET|DŁUGOŚĆ|HEX (małe litery bez spacji).';
  ans:=ids[8]||'|'||u||'|'||v||'|'||encode(substring(raw from u+1 for v),'hex');
 when 944 then
  origin:='PRESERVED/'||tag||'/'||a;u:=1+b%3;
  for i in 1..3 loop
   payload:=case when i=u then origin else origin||'/DIFF-'||i end;
   packet:=packet||jsonb_build_object('/evidence/'||ids[i]||'.copy',payload);
   cards:=cards||jsonb_build_array(jsonb_build_object('id',ids[i],'path','/evidence/'||ids[i]||'.copy'));
  end loop;
  digest:=encode(sha256(convert_to(origin,'UTF8')),'hex');
  board:=jsonb_build_object('kind','integrity','case',ids[8],'cards',cards,'digest',digest);
  reference:='Niezależny manifest opisuje zachowaną próbkę. Porównaj SHA-256 wszystkich kopii. Wybierz zgodną do kwarantanny analitycznej, bez usuwania oryginału.';
  rule:='CASE|ID|SHA256|PRESERVE.';
  ans:=ids[8]||'|'||ids[u]||'|'||digest||'|PRESERVE';
 when 951 then
  -- Sensor allocation: two independent required effects with exactly two slots.
  names:=array['PROCESS','FILE','NETWORK','DISPLAY','CLOCK','AUDIO'];u:=1+a%3;v:=1+(u+b%2)%3;
  for i in 1..6 loop k:=1+(i+rot-1)%6;cards:=cards||jsonb_build_array(jsonb_build_object('id',ids[i],'sensor',names[k],'cost',1,'channel',names[k]));if k in(u,v) then sel:=array_append(sel,ids[i]);end if;end loop;
  board:=jsonb_build_object('kind','sensors','case',ids[8],'cards',cards,'slots',2,'required',jsonb_build_array(names[u],names[v]));
  reference:='W fikcyjnym obserwatorium można włączyć dwa kanały. Zlecenie wymaga pomiaru dwóch konkretnych klas efektów. Dobierz odpowiednie sensory; nie uruchamiamy kodu aplikacji ani prawdziwej maszyny wirtualnej.';
  rule:='CASE|ID,ID (rosnąco)|OBSERVE.';
  ans:=ids[8]||'|'||array_to_string(sel,',')||'|OBSERVE';
 when 952,953 then
  -- Executable data-only model: synthetic event tape, no process execution.
  -- Same timing and scenario structure, experimental control changes only one condition.
  u:=get_byte(h,0)%2;v:=1+get_byte(h,1)%3;baseline:=2+get_byte(h,2)%5;
  truth:=st=2;
  for i in 1..8 loop
   time_:=baseline+i*3;
   state_:=case i when 1 then 'START' when 2 then 'READ_CONFIG' when 3 then 'OPEN_WINDOW' when 4 then 'WRITE_MARKER' when 5 then 'QUEUE_REQUEST' when 6 then 'REQUEST_RESULT' when 7 then 'CLOSE_WINDOW' else 'STOP' end;
   payload:=case when i=4 then 'MARKER-'||tag when i=5 then 'REQ-'||tag when i=6 then case when st=3 or u=0 then 'BLOCKED' else 'DELIVERED' end else 'LOCAL' end;
   cards:=cards||jsonb_build_array(jsonb_build_object('id',ids[i],'time',time_,'event',state_,'channel',(array['PROCESS','FILE','DISPLAY','FILE','NETWORK','NETWORK','DISPLAY','PROCESS'])[i],'result',payload));
  end loop;
  board:=jsonb_build_object('kind','replay','case',ids[8],'cards',cards,'mode',case when st=2 then 'BASELINE' else 'CONTROL: CHANNEL CLOSED' end,'question',case when st=2 then 'Ustal pierwszy potwierdzony zapis znacznika i wynik żądania.' else 'Porównaj zapis znacznika i wynik żądania z przebiegiem bazowym.' end);
  reference:=case when st=2 then 'Odtwórz taśmę zdarzeń do końca. Zapis znacznika jest lokalny; kolejka żądania nie dowodzi jego dostarczenia. Odczytaj WRITE_MARKER, REQUEST_RESULT i czas pomiędzy nimi.' else 'W próbie kontrolnej kanał sieciowy jest zamknięty. Porównaj lokalny WRITE_MARKER i REQUEST_RESULT. Zapis lokalny pozostaje, wynik żądania może być zablokowany już w przebiegu bazowym. Nie wnioskuj o dostarczeniu bez potwierdzenia.' end;
  rule:=case when st=2 then 'CASE|ID_ZAPISU|ID_WYNIKU|DELIVERED lub BLOCKED|RÓŻNICA_CZASU.' else 'CASE|ID_WYNIKU|UNCHANGED lub CHANGED (względem bazowego wyniku)|LOCAL_PERSISTS.' end;
  ans:=case when st=2 then ids[8]||'|'||ids[4]||'|'||ids[6]||'|'||case when u=0 then 'BLOCKED' else 'DELIVERED' end||'|6' else ids[8]||'|'||ids[6]||'|'||case when u=0 then 'UNCHANGED' else 'CHANGED' end||'|LOCAL_PERSISTS' end;
 when 954 then
  names:=array['Lokalny zapis znacznika','Potwierdzony wynik żądania','Próba kontrolna z zamkniętym kanałem','Tożsamość sprawcy','Intencja autora','Skuteczność poza modelem'];
  for i in 1..6 loop k:=1+(i+rot-1)%6;cards:=cards||jsonb_build_array(jsonb_build_object('id',ids[i],'claim',names[k],'basis',case when k<=3 then 'OBSERVATION' else 'INFERENCE' end,'source',case when k<=3 then 'RECORDED' else 'NO_DATA' end));if k<=3 then sel:=array_append(sel,ids[i]);end if;end loop;
  board:=jsonb_build_object('kind','claims','case',ids[8],'cards',cards);
  reference:='Raport obejmuje wyłącznie zaobserwowane skutki w modelu. Nie przypisuj intencji, tożsamości ani skuteczności poza środowiskiem. Wskaż twierdzenia mające zarejestrowaną podstawę.';
  rule:='CASE|ID,ID,ID (rosnąco)|MODEL_ONLY.';
  ans:=ids[8]||'|'||array_to_string(sel,',')||'|MODEL_ONLY';
 when 961 then
  -- Session reconstruction from packet metadata. All addresses are abstract labels.
  u:=1+a%3;sid:='S-'||tag||'-'||u;
  names:=array['CLIENT-A','CLIENT-B','CLIENT-C'];src:=names[u];
  for i in 1..6 loop
   k:=1+(i+rot-1)%6;
   cards:=cards||jsonb_build_array(jsonb_build_object('id',ids[i],'time',10+k*3,'session',case when k in(1,3,5) then sid else 'OTHER-'||k end,'from',case when k=3 then 'ARCHIVE' when k in(1,5) then src else names[1+((u+k)%3)] end,'to',case when k=3 then src when k in(1,5) then 'ARCHIVE' else 'PROXY' end,'phase',case when k=1 then 'OPEN' when k=3 then 'ACK' when k=5 then 'DATA' else 'UNRELATED' end,'bytes',case when k=5 then 40+b%120 else 0 end));
   if k in(1,3,5) then sel[(k+1)/2]:=ids[i];end if;
  end loop;
  board:=jsonb_build_object('kind','network','case',ids[8],'cards',cards,'session',sid,'client',src,'nodes',jsonb_build_array('CLIENT-A','CLIENT-B','CLIENT-C','PROXY','ARCHIVE'));
  reference:='Odtwórz wskazaną sesję według ID, kierunku i czasu. OPEN od klienta, ACK z archiwum, DATA od klienta. Inne sesje są szumem. Podaj identyfikatory w kolejności chronologicznej i liczbę bajtów danych.';
  rule:='CASE|ID_OPEN,ID_ACK,ID_DATA|BAJTY.';
  ans:=ids[8]||'|'||array_to_string(sel,',')||'|'||(40+b%120);
 when 962 then
  limit_:=60+a%40;u:=1+b%6;v:=1+(u+c%5)%6;
  for i in 1..6 loop
   n:=case when i in(u,v) then limit_+1+(a+i)%40 else limit_-1-(b+i)%30 end;
   cards:=cards||jsonb_build_array(jsonb_build_object('id',ids[i],'window',i,'bytes',n,'source','SENSOR-'||tag));
   if i in(u,v) then sel:=array_append(sel,ids[i]);end if;
  end loop;
  board:=jsonb_build_object('kind','traffic','case',ids[8],'cards',cards,'threshold',limit_);
  reference:='W modelu okno jest anomalne tylko gdy liczba bajtów przekracza próg z odprawy. Ustaw próg na wykresie, sprawdź różne wartości i wskaż dwa przekroczenia. Przekroczenie nie dowodzi złośliwości.';
  rule:='CASE|ID,ID (rosnąco)|THRESHOLD_EXCEEDED.';
  ans:=ids[8]||'|'||array_to_string(sel,',')||'|THRESHOLD_EXCEEDED';
 when 963 then
  u:=a%2;sid:='TRACE-'||tag;
  names:=array['SENSOR','GATEWAY','RECEIVER','COMMENT','OTHER_CASE','CACHE'];
  for i in 1..6 loop
   k:=1+(i+rot-1)%6;
   cards:=cards||jsonb_build_array(jsonb_build_object('id',ids[i],'source',names[k],'trace',case when k=5 then 'OTHER' else sid end,'signed',k in(1,2,3,5),'result',case k when 1 then 'ATTEMPT' when 2 then 'FORWARDED' when 3 then case when u=1 then 'COMMITTED' else 'REJECTED' end when 4 then 'COMMITTED' when 5 then 'COMMITTED' else 'UNKNOWN' end));
   if k=3 then ans:=ids[8]||'|'||ids[i]||'|'||case when u=1 then 'CONFIRMED' else 'ATTEMPT_ONLY' end;end if;
  end loop;
  board:=jsonb_build_object('kind','corroborate','case',ids[8],'cards',cards,'trace',sid);
  reference:='Rozstrzygnięcie wymaga podpisanego potwierdzenia RECEIVER dla właściwego TRACE. FORWARDED oznacza przekazanie, nie zapis. Niepodpisane komentarze i obca sprawa nie są dowodem. COMMITTED potwierdza zapis w modelu, REJECTED tylko próbę.';
  rule:='CASE|ID_POTWIERDZENIA|CONFIRMED lub ATTEMPT_ONLY.';
 when 964 then
  names:=array['Zachowaj materiał','Udokumentuj źródła','Zgłoś do uprawnionego zespołu','Usuń oryginał','Przypisz winę osobie','Rozszerz zakres bez zgody'];
  codes:=array['PRESERVE','DOCUMENT','REFER','DELETE','ACCUSE','OUT_OF_SCOPE'];
  for i in 1..6 loop k:=1+(i+rot-1)%6;cards:=cards||jsonb_build_array(jsonb_build_object('id',ids[i],'action',codes[k],'name',names[k],'requires',case k when 2 then 'PRESERVE' when 3 then 'DOCUMENT' else 'NONE' end));if k<=3 then sel[k]:=ids[i];end if;end loop;
  board:=jsonb_build_object('kind','investigate','case',ids[8],'cards',cards);
  reference:='Zlecenie pozwala zabezpieczyć materiał, udokumentować jego źródła i przekazać sprawę uprawnionemu zespołowi. Ułóż plan w kolejności zależności. Nie kasuj dowodów, nie przypisuj winy i nie rozszerzaj mandatu.';
  rule:='CASE|ID,ID,ID w kolejności działań|REFER.';
  ans:=ids[8]||'|'||array_to_string(sel,',')||'|REFER';
 end case;
 if ans is null or ans='' then raise exception 'Missing observatory answer %/%',m,st;end if;
 packet:=packet||jsonb_build_object('/evidence/observatory-'||st||'.json',board::text,'/evidence/brief-'||st||'.txt',rule,'/evidence/'||st||'-reference.txt',reference);
 result:=result||jsonb_build_object(case when st=1 then 'files' else 'stage'||st end,packet);answers:=array_append(answers,ans);
 end loop;
 return result||jsonb_build_object('answers',answers,'review','Wnioski wyłącznie z obserwacji i zweryfikowanego materiału modelowego. Raporty: '||array_to_string(answers,' → '));
end $$;
revoke all on function agc_ctf_private.observatory_case(integer,text) from public,anon,authenticated;
do $wire$ declare r record; target regprocedure; def text; begin
for r in select * from(values ('console_case','if m between 91 and 93 then','if m between 94 and 96 then return agc_ctf_private.observatory_case(m,secret);end if; if m between 91 and 93 then'),
('shadow_case','between 44 and 93','between 44 and 96'),
('agc_ctf','between 13 and 93','between 13 and 96'),
('agc_ctf','between 26 and 93','between 26 and 96'),
('agc_ctf','between 76 and 93','between 76 and 96'),
('agc_ctf_help','between 26 and 93','between 26 and 96'),
('agc_ctf_operation_stage','between 13 and 93','between 13 and 96'),
('agc_ctf_operation_stage','91,92,93 then','91,92,93,94,95,96 then'),
('agc_ctf_operation_stage','between 76 and 93','between 76 and 96'),
('agc_ctf_stage_catalog','between 2 and 93','between 2 and 96'),
('agc_ctf_foundation_report','between 1 and 93','between 1 and 96'),
('record_assessment_stage','between 1 and 93','between 1 and 96'),
('campaign_score','between 76 and 93','between 76 and 96'),
('agc_ctf_help','when 91 then (array[','when 94 then (array[''Porównaj TP i FP na oznaczonych próbkach.'',''Dopasuj dokładny tekst we wszystkich plikach.'',''Offset od zera, długość w bajtach.'',''Porównaj rzeczywiste SHA-256.''])[lvl] when 95 then (array[''Dobierz kanały do zlecenia.'',''Kolejka nie jest potwierdzeniem dostawy.'',''Porównaj wyniki przebiegów, nie tylko intencje.'',''Raportuj wyłącznie obserwacje.''])[lvl] when 96 then (array[''Koreluj ID sesji, kierunek i czas.'',''Próg oznacza przekroczenie, nie winę.'',''Szukaj podpisanego odbiorcy właściwego TRACE.'',''Zachowaj, udokumentuj, przekaż.''])[lvl] when 91 then (array[')) p(fn,old,new) loop
select oid::regprocedure into strict target from pg_proc where pronamespace='agc_ctf_private'::regnamespace and proname=r.fn;
def:=pg_get_functiondef(target);if strpos(def,r.old)=0 then raise exception 'Unexpected definition of %: %',target,r.old;end if;execute replace(def,r.old,r.new);
end loop;end $wire$;
insert into agc_ctf_private.operation_catalog(mission,title,difficulty,ready) values (94,'Signature Foundry',9,false),(95,'Behavior Observatory',9,false),(96,'Packet Tribunal',9,false);
insert into agc_ctf_private.nice_statement_220 values ('T1381','Scan digital media for viruses'),('K1091','Knowledge of media forensics'),('S0477','Skill in identifying anomalous activity'),('S0604','Skill in extracting forensics data in diverse media'),('S0589','Skill in preserving digital evidence integrity'),('T1325','Document digital evidence'),('S0857','Skill in performing dynamic analysis'),('K0788','Knowledge of adversarial tactics principles and practices'),('T1104','Document what is known about intrusions'),('K0817','Knowledge of event correlation tools and techniques'),('S0732','Skill in recognizing malicious network activity in traffic'),('T1137','Investigate suspicious activity and alleged digital crimes'),('S0856','Skill in performing digital evidence analysis'),('K1270','Knowledge of suspicious activity response processes') on conflict do nothing;
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (94,1,'nice','T1381','signature-foundry-1',1,10,9),
(94,1,'nice','K1091','signature-foundry-1',1,10,9),
(94,1,'ecsf','knowledge:Digital forensics analysis procedures','signature-foundry-1',1,10,9),
(94,2,'nice','T1381','signature-foundry-2',1,10,9),
(94,2,'nice','S0477','signature-foundry-2',1,10,9),
(94,2,'ecsf','tasks:Identify, recover, extract, document and analyse digital evidence','signature-foundry-2',1,10,9),
(94,3,'nice','S0604','signature-foundry-3',1,10,9),
(94,3,'nice','K1091','signature-foundry-3',1,10,9),
(94,3,'ecsf','tasks:Identify, recover, extract, document and analyse digital evidence','signature-foundry-3',1,10,9),
(94,4,'nice','S0589','signature-foundry-4',1,10,9),
(94,4,'nice','T1325','signature-foundry-4',1,10,9),
(94,4,'ecsf','tasks:Preserve and protect digital evidence and make it available to authorised stakeholders','signature-foundry-4',1,10,9),
(95,1,'nice','S0857','behavior-observatory-1',1,10,9),
(95,1,'nice','K0788','behavior-observatory-1',1,10,9),
(95,1,'ecsf','knowledge:Malware analysis tools','behavior-observatory-1',1,10,9),
(95,2,'nice','S0857','behavior-observatory-2',1,10,9),
(95,2,'nice','T1104','behavior-observatory-2',1,10,9),
(95,2,'ecsf','knowledge:Digital forensics analysis procedures','behavior-observatory-2',1,10,9),
(95,3,'nice','S0857','behavior-observatory-3',1,10,9),
(95,3,'nice','K0817','behavior-observatory-3',1,10,9),
(95,3,'ecsf','skills:Identify, analyse and correlate cybersecurity events','behavior-observatory-3',1,10,9),
(95,4,'nice','T1104','behavior-observatory-4',1,10,9),
(95,4,'nice','T1325','behavior-observatory-4',1,10,9),
(95,4,'ecsf','tasks:Systematically and deterministic document, report and present digital forensic analysis findings and results','behavior-observatory-4',1,10,9),
(96,1,'nice','S0732','packet-tribunal-1',1,10,9),
(96,1,'nice','K0817','packet-tribunal-1',1,10,9),
(96,1,'ecsf','skills:Identify, analyse and correlate cybersecurity events','packet-tribunal-1',1,10,9),
(96,2,'nice','S0732','packet-tribunal-2',1,10,9),
(96,2,'nice','S0477','packet-tribunal-2',1,10,9),
(96,2,'ecsf','skills:Identify, analyse and correlate cybersecurity events','packet-tribunal-2',1,10,9),
(96,3,'nice','T1137','packet-tribunal-3',1,10,9),
(96,3,'nice','S0856','packet-tribunal-3',1,10,9),
(96,3,'ecsf','tasks:Identify, recover, extract, document and analyse digital evidence','packet-tribunal-3',1,10,9),
(96,4,'nice','K1270','packet-tribunal-4',1,10,9),
(96,4,'nice','T1325','packet-tribunal-4',1,10,9),
(96,4,'ecsf','tasks:Develop digital forensics investigation policy, plans and procedures','packet-tribunal-4',1,10,9);
do $test$ declare m int;i int;st int;x jsonb;y jsonb;a jsonb;b jsonb;
begin for m in 94..96 loop for i in 1..128 loop
x:=agc_ctf_private.observatory_case(m,'qa-'||i);y:=agc_ctf_private.observatory_case(m,'other-'||i);
if jsonb_array_length(x->'answers')<>4 then raise exception 'Stage count';end if;a:=x->'files';
for st in 2..4 loop b:=x->('stage'||st);if b is null or exists(select 1 from jsonb_object_keys(b) k where a?k) then raise exception 'Stage overlap';end if;a:=a||b;end loop;
for st in 0..3 loop if x->'answers'->>st=y->'answers'->>st then raise exception 'Cross identity collision';end if;end loop;
end loop;end loop;end $test$;