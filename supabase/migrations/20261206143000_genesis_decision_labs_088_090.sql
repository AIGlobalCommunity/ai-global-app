-- All inputs are synthetic, local to the authenticated training case.
create function agc_ctf_private.decision_lab_case(m integer, secret text) returns jsonb
language plpgsql immutable strict set search_path='' as $$
declare h bytea:=sha256(convert_to(secret||':decision-lab:'||m,'UTF8')); tag text:=upper(substr(encode(h,'hex'),1,12));
 st int;i int;k int;r int;rot int;a int;b int;c int;u int;v int;n int;mask int;best int;bestcost int;cost int;value int;cover int;budget int;choice text;bestids text;ids text[];sel text[];ans text;rule text;reference text;result jsonb:='{}';packet jsonb;board jsonb;cards jsonb;answers text[]:='{}';
 costs int[];values_ int[];coverage int[];bytes_ int[];obs int[];bits int[];orig text;copy_ text;expected text;payload text;digest text;raw bytea;names text[];starts int[];lengths int[];limits int[];lowers int[];beststart int[];x int;y int;z int;finish int;bestfinish int;auth text;target int;
begin
 if m not between 88 and 90 then raise exception 'Unsupported decision lab';end if;
 -- For OP090, the original and revised schedule are recomputed from one case seed.
 for st in 1..4 loop
  a:=get_byte(h,st);b:=get_byte(h,st+4);c:=get_byte(h,st+8);rot:=get_byte(h,st+12)%8;
  packet:='{}';cards:='[]';ids:='{}';sel:='{}';ans:=null;
  for i in 1..8 loop ids[i]:='D'||tag||'-'||st||'-'||i;end loop;
  case 10*m+st
  when 881 then
   -- Multi-objective bounded selection. All eight choices are meaningful.
   budget:=12+a%4;costs:='{}';values_:='{}';coverage:='{}';
   for i in 1..8 loop
    k:=1+(i+rot-1)%8;costs[i]:=2+(get_byte(h,16+k)%5);values_[i]:=3+(get_byte(h,k)%11);
    coverage[i]:=(array[1,2,4,3,5,6,1,2])[k];
    -- A feasible reference trio exists within even the smallest budget.
    if k<=3 then costs[i]:=2+(get_byte(h,16+k)%3);end if;
    cards:=cards||jsonb_build_array(jsonb_build_object('id',ids[i],'name',(array['Boot','Journal','Allocation','Metadata + boot','Journal + allocation','Metadata + journal','Boot backup','Journal backup'])[k],'cost',costs[i],'value',values_[i],'coverage',coverage[i]));
   end loop;
   best:=-1;bestcost:=999;bestids:='';
   for mask in 1..255 loop
    cost:=0;value:=0;cover:=0;sel:='{}';
    for i in 1..8 loop if (mask & (1<<(i-1)))<>0 then cost:=cost+costs[i];value:=value+values_[i];cover:=cover|coverage[i];sel:=array_append(sel,ids[i]);end if;end loop;
    choice:=array_to_string(sel,',');
    if cost<=budget and cover=7 and (value>best or (value=best and cost<bestcost) or (value=best and cost=bestcost and choice<bestids)) then best:=value;bestcost:=cost;bestids:=choice;end if;
   end loop;
   board:=jsonb_build_object('kind','budget','budget',budget,'cards',cards,'legend',jsonb_build_array('Rozruch','Dziennik','Alokacja'));
   reference:='Każdy sektor kosztuje jednostki czasu i ma wartość dowodową. Pokrycie oznacza bitmaskę: 1=rozruch, 2=dziennik, 4=alokacja. Wybierz zestaw mieszczący się w budżecie, obejmujący wszystkie trzy obszary. Maksymalizuj sumę wartości, potem minimalizuj koszt, potem wybierz leksykograficznie najmniejszą listę ID. Możesz testować dowolne kombinacje na planszy przed złożeniem raportu.';
   rule:='Podaj ID wybranych sektorów rosnąco (przecinki), następnie koszt i wartość: ID,ID,...|KOSZT|WARTOŚĆ.';
   ans:=bestids||'|'||bestcost||'|'||best;
  when 882 then
   -- Read-only synthetic byte arrays. Bit index 0 is the least significant bit.
   raw:=substring(h from 1 for 12);orig:=encode(raw,'hex');
   u:=a%12;v:=(u+1+b%11)%12;bits:=array[c%8,(c+1+b%7)%8];
   raw:=set_byte(raw,u,get_byte(raw,u)#(1<<bits[1]));raw:=set_byte(raw,v,get_byte(raw,v)#(1<<bits[2]));copy_:=encode(raw,'hex');
   board:=jsonb_build_object('kind','bits','original',orig,'copy',copy_,'case',ids[1]);
   packet:=jsonb_build_object('/evidence/source-hex.txt',orig,'/evidence/copy-hex.txt',copy_);
   reference:='Dwie syntetyczne 12-bajtowe próbki reprezentują obraz źródłowy i kopię. Zaznacz różnice na mikroskopie. Bajty numerowane od 0, bit 0 to najmłodszy bit. Nie zmieniaj oryginału. Rozróżnij offset bajtu od numeru bitu.';
   rule:='Podaj znacznik sprawy i obie różnice w kolejności rosnącego offsetu, format CASE|OFFSET:BIT|OFFSET:BIT.';
   ans:=ids[1]||'|'||case when u<v then u||':'||bits[1]||'|'||v||':'||bits[2] else v||':'||bits[2]||'|'||u||':'||bits[1] end;
  when 883 then
   -- A teaching-only partition descriptor: two little-endian uint16 values.
   n:=192+a%64;u:=16+b%16;v:=30+c%30;
   for i in 1..4 loop
    k:=1+(i+rot-1)%4;
    x:=(array[u,n-5,4,0])[k];y:=(array[v,12,10,n+1])[k];
    payload:=lpad(to_hex(x%256),2,'0')||lpad(to_hex(x/256),2,'0')||lpad(to_hex(y%256),2,'0')||lpad(to_hex(y/256),2,'0');
    cards:=cards||jsonb_build_array(jsonb_build_object('id',ids[i],'hex',payload));
    if k=1 then ans:=ids[i]||'|'||u||'|'||(u+v-1);end if;
   end loop;
   board:=jsonb_build_object('kind','partition','sectors',n,'reserved',16,'cards',cards);
   reference:='Uproszczony dydaktyczny deskryptor (nie prawdziwy MBR/GPT): 2 bajty little endian początku + 2 bajty little endian długości. Obraz liczy podaną liczbę sektorów, sektory 0–15 są zarezerwowane. Poprawny zakres ma start >=16, długość >0 i start+długość <= liczba sektorów. Ostatni sektor jest włącznie.';
   rule:='Podaj ID jedynego poprawnego deskryptora i jego granice: ID|START|OSTATNI.';
  when 884 then
   orig:='IMAGE/'||tag||'/'||a||'/'||b;copy_:=orig;digest:=encode(sha256(convert_to(orig,'UTF8')),'hex');u:=1+a%3;
   for i in 1..3 loop
    payload:=case when i=u then orig else orig||'/'||i end;
    packet:=packet||jsonb_build_object('/evidence/'||ids[i]||'.img',payload);
    cards:=cards||jsonb_build_array(jsonb_build_object('id',ids[i],'path','/evidence/'||ids[i]||'.img','length',octet_length(payload)));
   end loop;
   board:=jsonb_build_object('kind','hash','digest',digest,'cards',cards);
   reference:='Niezależny manifest zawiera SHA-256 źródłowej próbki. Pliki .img są tekstowymi modelami fragmentów obrazu, nie prawdziwymi dyskami. Oblicz skróty kopii w konsoli lub za pomocą porównywarki pojedynczego pliku, wybierz kopię zgodną i udokumentuj skrót. Nie wykonuj operacji zapisu.';
   rule:='ID zgodnej kopii|SHA256|PRESERVE.';
   ans:=ids[u]||'|'||digest||'|PRESERVE';
  when 891 then
   -- Two falsifiable hypotheses: reversal versus XOR by supplied calibration mask.
   mask:=1+b%255;u:=a%2;bytes_:=array[2+c%100,120+a%70,20+b%70,230+c%20];
   orig:='';copy_:='';
   for i in 1..4 loop orig:=orig||lpad(to_hex(bytes_[i]),2,'0');v:=case when u=0 then bytes_[5-i] else bytes_[i]#mask end;copy_:=copy_||lpad(to_hex(v),2,'0');end loop;
   -- Require the two models to disagree; the first two source bytes have disjoint ranges.
   if copy_=lpad(to_hex(bytes_[1]#mask),2,'0')||lpad(to_hex(bytes_[2]#mask),2,'0')||lpad(to_hex(bytes_[3]#mask),2,'0')||lpad(to_hex(bytes_[4]#mask),2,'0') and u=0 then
    mask:=case when mask=255 then 1 else mask+1 end;
   elsif u=1 and copy_=lpad(to_hex(bytes_[4]),2,'0')||lpad(to_hex(bytes_[3]),2,'0')||lpad(to_hex(bytes_[2]),2,'0')||lpad(to_hex(bytes_[1]),2,'0') then
    mask:=case when mask=255 then 1 else mask+1 end;copy_:='';for i in 1..4 loop copy_:=copy_||lpad(to_hex(bytes_[i]#mask),2,'0');end loop;
   end if;
   board:=jsonb_build_object('kind','hypothesis','input',orig,'observed',copy_,'mask',mask,'case',ids[1]);
   reference:='Dwie hipotezy: REVERSE odwraca kolejność bajtów, XOR stosuje podaną maskę do każdego bajtu. Uruchom obie symulacje na próbce kalibracyjnej; policz liczbę różniących się bajtów. Wybierz model zgodny z obserwacją. To model uszkodzenia, nie rzeczywiste szyfrowanie.';
   rule:='CASE|REVERSE lub XOR|LICZBA_RÓŻNIC_MODELU_ODRZUCONEGO. Licz różne bajty, nie bity.';
   n:=0;for i in 1..4 loop if bytes_[5-i]<>(bytes_[i]#mask) then n:=n+1;end if;end loop;
   ans:=ids[1]||'|'||case when u=0 then 'REVERSE' else 'XOR' end||'|'||n;
  when 892 then
   bytes_:='{}';mask:=0;u:=1+a%5;
   for i in 1..5 loop bytes_[i]:=get_byte(h,16+i);mask:=mask#bytes_[i];end loop;
   for i in 1..5 loop cards:=cards||jsonb_build_array(jsonb_build_object('position',i-1,'hex',case when i=u then '??' else lpad(to_hex(bytes_[i]),2,'0') end));end loop;
   board:=jsonb_build_object('kind','parity','cards',cards,'parity',lpad(to_hex(mask),2,'0'),'case',ids[1]);
   reference:='Pięć bajtów danych i szósty bajt parzystości XOR. Jedna znana pozycja jest nieczytelna; XOR wszystkich pięciu bajtów musi równać się parzystości. W laboratorium można testować hipotezę o brakującym bajcie. Nie zakładaj, że XOR naprawia więcej niż jeden brak.';
   rule:='CASE|OFFSET_BAJTU|ODTWORZONY_HEX (dwie małe cyfry HEX).';
   ans:=ids[1]||'|'||(u-1)||'|'||lpad(to_hex(bytes_[u]),2,'0');
  when 893 then
   orig:='RECOVERED/'||tag||'/'||a||'/'||b;u:=1+c%3;digest:=encode(sha256(convert_to(orig,'UTF8')),'hex');
   for i in 1..3 loop
    payload:=case when i=u then orig else orig||'/'||i end;
    packet:=packet||jsonb_build_object('/evidence/'||ids[i]||'.rec',payload);
    cards:=cards||jsonb_build_array(jsonb_build_object('id',ids[i],'path','/evidence/'||ids[i]||'.rec','length',octet_length(payload)));
   end loop;
   board:=jsonb_build_object('kind','hash','cards',cards,'digest',digest);
   reference:='Otrzymano niezależny manifest źródła i trzy kandydackie rekonstrukcje. Nie ufaj poprzedniej hipotezie bez sprawdzenia. Porównaj rzeczywiste SHA-256. Zgodność potwierdza próbkę, nie stan całego nośnika.';
   rule:='ID zgodnej próbki|SHA256|SAMPLE_ONLY.';
   ans:=ids[u]||'|'||digest||'|SAMPLE_ONLY';
  when 894 then
   -- Explicit scope, with source fields meaningful to an incident report.
   for i in 1..6 loop
    k:=1+(i+rot-1)%6;cards:=cards||jsonb_build_array(jsonb_build_object('id',ids[i],'name',(array['Identyfikator incydentu','Czas UTC','Skrót próbki','Prywatna korespondencja','Token dostępu','Dane innej sprawy'])[k],'scope',case when k<=3 then 'CASE' else 'OUT' end,'value',case when k=1 then 'INC-'||tag when k=2 then '2035-04-22T08:'||lpad((a%60)::text,2,'0')||':00Z' when k=3 then substr(encode(h,'hex'),1,16) else '[syntetyczne dane wyłączone]' end));
    if k<=3 then sel:=array_append(sel,ids[i]);end if;
   end loop;
   board:=jsonb_build_object('kind','disclosure','cards',cards,'purpose','Identyfikator incydentu, czas UTC i skrót próbki. Bez danych prywatnych i sekretów.');
   reference:='Zlecenie przewiduje wyłącznie minimalny raport z identyfikatorem incydentu, czasem UTC i skrótem próbki. Dane prywatne, tokeny i dane innej sprawy nie są potrzebne ani objęte zgodą.';
   rule:='ID trzech dozwolonych pól rosnąco, rozdzielone przecinkami, następnie |MINIMISED.';
   ans:=array_to_string(sel,',')||'|MINIMISED';
  when 901,902 then
   -- Three independent agencies share a single acquisition resource. Slots are inclusive start/exclusive end.
   lengths:=array[2+get_byte(h,0)%2,2,1+get_byte(h,1)%2];
   lowers:=case when st=1 then array[0,1,0] else array[4,0,1] end;
   limits:=case when st=1 then array[4,7,9] else array[9,4,9] end;
   bestfinish:=999;beststart:=null;
   for x in lowers[1]..limits[1]-lengths[1] loop
    for y in lowers[2]..limits[2]-lengths[2] loop
     for z in lowers[3]..limits[3]-lengths[3] loop
      if (x+lengths[1]<=y or y+lengths[2]<=x) and (x+lengths[1]<=z or z+lengths[3]<=x) and (y+lengths[2]<=z or z+lengths[3]<=y) then
       finish:=greatest(x+lengths[1],y+lengths[2],z+lengths[3]);
       if finish<bestfinish or (finish=bestfinish and array[x,y,z]<beststart) then bestfinish:=finish;beststart:=array[x,y,z];end if;
      end if;
     end loop;
    end loop;
   end loop;
   for i in 1..3 loop cards:=cards||jsonb_build_array(jsonb_build_object('id',ids[i],'name',(array['ALFA','BRAVO','CHARLIE'])[i],'duration',lengths[i],'earliest',lowers[i],'deadline',limits[i]));end loop;
   board:=jsonb_build_object('kind','schedule','cards',cards,'horizon',9,'case',ids[4],'notice',case when st=1 then 'Pierwotna autoryzacja: jedno stanowisko, trzy zespoły.' else 'NOWA PODPISANA DECYZJA: ALFA nie może rozpocząć przed 4; BRAVO musi zakończyć do 4. Pierwotny plan jest nieaktualny.' end);
   reference:='Jedno współdzielone stanowisko, trzy niezależne zespoły. Czynności nie mogą nakładać się w czasie, muszą zmieścić się w zatwierdzonych oknach [earliest,deadline). Ustal najwcześniejsze możliwe zakończenie, w remisie leksykograficznie najmniejsze czasy startu ALFA, BRAVO, CHARLIE. Sprawdź symulację na osi czasu.';
   rule:='CASE|START_ALFA|START_BRAVO|START_CHARLIE|KONIEC.';
   ans:=ids[4]||'|'||array_to_string(beststart,'|')||'|'||bestfinish;
  when 903 then
   for i in 1..7 loop
    k:=1+(i+rot-1)%7;
    cards:=cards||jsonb_build_array(jsonb_build_object('id',ids[i],'name',(array['Okno czynności','Kod konfliktu zasobu','Kontakt koordynatora','Treść dowodu','Hasło','Dane świadka','Niezwiązane zgłoszenie'])[k],'scope',case when k<=3 then 'SHARE' else 'HOLD' end,'value',case when k=1 then '4–9' when k=2 then 'CONFLICT-'||tag when k=3 then 'COORD-'||a else '[syntetyczne dane chronione]' end));
    if k<=3 then sel:=array_append(sel,ids[i]);end if;
   end loop;
   board:=jsonb_build_object('kind','disclosure','cards',cards,'purpose','Tylko uzgodnienie okna czynności, kodu konfliktu i kontaktu koordynatora. Bez przekazywania treści dowodów.');
   reference:='Symulacja koordynacji, bez rzeczywistych danych osobowych. Drugi zespół ma zgodę jedynie na informacje niezbędne do uniknięcia kolizji. Nie ma uprawnienia do pozostałych danych.';
   rule:='ID trzech pól rosnąco rozdzielone przecinkami, następnie |COORDINATION_ONLY.';
   ans:=array_to_string(sel,',')||'|COORDINATION_ONLY';
  when 904 then
   -- Independent signed acknowledgements for the revised plan. One team returns stale or unsigned approval.
   u:=1+a%3;v:=1+b%2;
   for i in 1..3 loop
    cards:=cards||jsonb_build_array(jsonb_build_object('id',ids[i],'name',(array['ALFA','BRAVO','CHARLIE'])[i],'revision',case when i=u and v=1 then 'R1' else 'R2' end,'signed',not(i=u and v=2),'decision','ACK'));
   end loop;
   board:=jsonb_build_object('kind','ack','cards',cards,'required','R2','case',ids[4]);
   reference:='Zatwierdzenie wymaga trzech podpisanych ACK dla rewizji R2. Brak lub stara rewizja oznacza HOLD. Nie rozpoczynaj prac i nie utożsamiaj deklaracji z aktualną autoryzacją. Zidentyfikuj zespół wymagający ponownego potwierdzenia.';
   rule:='CASE|ID niespełniającego warunków potwierdzenia|HOLD.';
   ans:=ids[4]||'|'||ids[u]||'|HOLD';
  end case;
  if ans is null or ans='' then raise exception 'No decision lab answer %/%',m,st;end if;
  packet:=packet||jsonb_build_object('/evidence/decision-'||st||'.json',board::text,'/evidence/brief-'||st||'.txt',rule,'/evidence/'||st||'-reference.txt',reference);
  result:=result||jsonb_build_object(case when st=1 then 'files' else 'stage'||st end,packet);answers:=array_append(answers,ans);
 end loop;
 return result||jsonb_build_object('answers',answers,'review','Zakończono niezależną ocenę czterech decyzji. Wyniki: '||array_to_string(answers,' → '));
end $$;
revoke all on function agc_ctf_private.decision_lab_case(integer,text) from public,anon,authenticated;
do $wire$ declare r record; target regprocedure; def text; begin
for r in select * from(values ('console_case','if m between 85 and 87 then','if m between 88 and 90 then return agc_ctf_private.decision_lab_case(m,secret);end if; if m between 85 and 87 then'),
('shadow_case','between 44 and 87','between 44 and 90'),
('agc_ctf','between 13 and 87','between 13 and 90'),
('agc_ctf','between 26 and 87','between 26 and 90'),
('agc_ctf','between 76 and 87','between 76 and 90'),
('agc_ctf_help','between 26 and 87','between 26 and 90'),
('agc_ctf_operation_stage','between 13 and 87','between 13 and 90'),
('agc_ctf_operation_stage','85,86,87 then','85,86,87,88,89,90 then'),
('agc_ctf_operation_stage','between 76 and 87','between 76 and 90'),
('agc_ctf_stage_catalog','between 2 and 87','between 2 and 90'),
('agc_ctf_foundation_report','between 1 and 87','between 1 and 90'),
('record_assessment_stage','between 1 and 87','between 1 and 90'),
('campaign_score','between 76 and 87','between 76 and 90'),
('agc_ctf_help','when 85 then (array[','when 88 then (array[''Pokryj wszystkie trzy obszary, porównaj koszt i wartość.'',''Bit 0 jest najmłodszy; porównuj offsety.'',''Ostatni sektor to start+długość-1.'',''Porównuj skróty, nie tylko rozmiary.''])[lvl] when 89 then (array[''Uruchom obie hipotezy na próbce.'',''XOR znanych bajtów i parzystości pozwala odtworzyć jeden brak.'',''Zgodność próbki nie dowodzi kompletności nośnika.'',''Przekaż tylko dane objęte zleceniem.''])[lvl] when 90 then (array[''Zaplanuj trzy niekolidujące przedziały.'',''Nowe okna zastępują pierwotne.'',''Udostępnij wyłącznie minimum koordynacyjne.'',''Sprawdź podpis i rewizję wszystkich potwierdzeń.''])[lvl] when 85 then (array[')) p(fn,old,new) loop
select oid::regprocedure into strict target from pg_proc where pronamespace='agc_ctf_private'::regnamespace and proname=r.fn;
def:=pg_get_functiondef(target);if strpos(def,r.old)=0 then raise exception 'Unexpected definition of %: %',target,r.old;end if;execute replace(def,r.old,r.new);
end loop;end $wire$;
insert into agc_ctf_private.operation_catalog(mission,title,difficulty,ready) values (88,'Evidence Cartographer',9,false),(89,'Hypothesis Lab',9,false),(90,'Joint Accord',9,false);
insert into agc_ctf_private.nice_statement_220 values ('T1199','Identify digital evidence for analysis'),('K1163','Knowledge of forensic image processing tools and techniques'),('S0652','Skill in performing bit-level analysis'),('S0491','Skill in processing digital forensic data'),('T1486','Process forensic images'),('S0589','Skill in preserving digital evidence integrity'),('K1147','Knowledge of data integrity principles and practices'),('S0482','Skill in performing forensic data analysis'),('K0696','Knowledge of digital forensic data principles and practices'),('T1607','Recover information from forensic data sources'),('S0475','Skill in recognizing digital forensics data'),('T1325','Document digital evidence'),('S0749','Skill in determining relevant information'),('T2053','Deconflict investigative activity with other law enforcement agencies'),('K0993','Knowledge of deconfliction processes'),('S0477','Skill in identifying anomalous activity'),('T1980','Develop digital evidence reports for internal and external partners'),('K1153','Knowledge of digital evidence handling principles and practices'),('T2052','Disseminate investigative report findings') on conflict do nothing;
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (88,1,'nice','T1199','evidence-cartographer-1',1,10,9),
(88,1,'nice','K1163','evidence-cartographer-1',1,10,9),
(88,1,'ecsf','tasks:Select and customise forensics testing, analysing and reporting techniques','evidence-cartographer-1',1,10,9),
(88,2,'nice','S0652','evidence-cartographer-2',1,10,9),
(88,2,'nice','S0491','evidence-cartographer-2',1,10,9),
(88,2,'ecsf','tasks:Identify, recover, extract, document and analyse digital evidence','evidence-cartographer-2',1,10,9),
(88,3,'nice','T1486','evidence-cartographer-3',1,10,9),
(88,3,'nice','K1163','evidence-cartographer-3',1,10,9),
(88,3,'ecsf','tasks:Identify, recover, extract, document and analyse digital evidence','evidence-cartographer-3',1,10,9),
(88,4,'nice','S0589','evidence-cartographer-4',1,10,9),
(88,4,'nice','K1147','evidence-cartographer-4',1,10,9),
(88,4,'ecsf','tasks:Preserve and protect digital evidence and make it available to authorised stakeholders','evidence-cartographer-4',1,10,9),
(89,1,'nice','S0482','hypothesis-lab-1',1,10,9),
(89,1,'nice','K0696','hypothesis-lab-1',1,10,9),
(89,1,'ecsf','knowledge:Digital forensics analysis procedures','hypothesis-lab-1',1,10,9),
(89,2,'nice','T1607','hypothesis-lab-2',1,10,9),
(89,2,'nice','S0491','hypothesis-lab-2',1,10,9),
(89,2,'ecsf','tasks:Identify, recover, extract, document and analyse digital evidence','hypothesis-lab-2',1,10,9),
(89,3,'nice','S0475','hypothesis-lab-3',1,10,9),
(89,3,'nice','S0589','hypothesis-lab-3',1,10,9),
(89,3,'ecsf','tasks:Identify, recover, extract, document and analyse digital evidence','hypothesis-lab-3',1,10,9),
(89,4,'nice','T1325','hypothesis-lab-4',1,10,9),
(89,4,'nice','S0749','hypothesis-lab-4',1,10,9),
(89,4,'ecsf','tasks:Systematically and deterministic document, report and present digital forensic analysis findings and results','hypothesis-lab-4',1,10,9),
(90,1,'nice','T2053','joint-accord-1',1,10,9),
(90,1,'nice','K0993','joint-accord-1',1,10,9),
(90,1,'ecsf','skills:Communicate, coordinate and cooperate with internal and external stakeholders','joint-accord-1',1,10,9),
(90,2,'nice','T2053','joint-accord-2',1,10,9),
(90,2,'nice','S0477','joint-accord-2',1,10,9),
(90,2,'ecsf','skills:Identify, analyse and correlate cybersecurity events','joint-accord-2',1,10,9),
(90,3,'nice','T1980','joint-accord-3',1,10,9),
(90,3,'nice','K1153','joint-accord-3',1,10,9),
(90,3,'ecsf','tasks:Cooperate and share information with authorities and professional groups','joint-accord-3',1,10,9),
(90,4,'nice','T2052','joint-accord-4',1,10,9),
(90,4,'nice','T1325','joint-accord-4',1,10,9),
(90,4,'ecsf','skills:Develop and communicate, detailed and reasoned investigation reports','joint-accord-4',1,10,9);
do $test$ declare m int;i int;st int;x jsonb;y jsonb;a jsonb;b jsonb;
begin for m in 88..90 loop for i in 1..128 loop
x:=agc_ctf_private.decision_lab_case(m,'qa-'||i);y:=agc_ctf_private.decision_lab_case(m,'other-'||i);
if jsonb_array_length(x->'answers')<>4 then raise exception 'Stage count';end if;a:=x->'files';
for st in 2..4 loop b:=x->('stage'||st);if b is null or exists(select 1 from jsonb_object_keys(b) k where a?k) then raise exception 'Stage overlap';end if;a:=a||b;end loop;
for st in 0..3 loop if x->'answers'->>st=y->'answers'->>st then raise exception 'Cross identity collision';end if;end loop;
end loop;end loop;end $test$;