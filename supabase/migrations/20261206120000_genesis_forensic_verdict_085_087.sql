-- Synthetic training only; no access to real hosts, tools or persons.
create function agc_ctf_private.forensic_verdict_case(m integer, secret text) returns jsonb
language plpgsql immutable strict set search_path='' as $$
declare
 h bytea:=sha256(convert_to(secret||':forensic-verdict:'||m,'UTF8')); tag text:=upper(substr(encode(h,'hex'),1,12));
 a int;b int;c int;st int;i int;k int;rot int;id text;ids text[];sel text[];ans text;rule text;reference text;records text;packet jsonb;result jsonb:='{}';answers text[]:='{}';
 vals int[];kinds text[];families text[];labels text[];paths text[];magic text[];payload text;digest text;u int;v int;score int;best int;bestpair text;choice text;
begin
 if m not between 85 and 87 then raise exception 'Unsupported forensic verdict lab';end if;
 for st in 1..4 loop
  a:=100+get_byte(h,st);b:=10+get_byte(h,st+4)%30;c:=5+get_byte(h,st+8)%12;rot:=get_byte(h,st+12)%6;
  ids:='{}';packet:='{}';sel:='{}'; for i in 1..6 loop ids[i]:='V'||tag||'-'||st||'-'||i;end loop;
  case 10*m+st
  when 851 then
   records:='id | from_event | to_event | signed | relation | time_s';
   reference:='Rekonstruuj jedyny potwierdzony łańcuch START -> EXEC -> WRITE -> END. Akceptuj wyłącznie signed=YES i relation=OBSERVED. Czas na krawędzi oznacza chwilę zdarzenia docelowego.';
   vals:=array[a,a+b,a+b+c,a+1,a+b+1,a+b+c+1];
   for i in 1..6 loop
    k:=1+(i+rot-1)%6;
    records:=records||chr(10)||concat_ws(' | ',ids[i],(array['START','EXEC','WRITE','START','EXEC','OTHER'])[k],(array['EXEC','WRITE','END','WRITE','END','END'])[k],case when k=4 then 'NO' else 'YES' end,case when k=5 then 'INFERRED' else 'OBSERVED' end,vals[k]);
    if k<=3 then sel[k]:=ids[i];end if;
   end loop;
   rule:='Podaj trzy ID krawędzi w kolejności przejścia i czas od EXEC do END. Format ID|ID|ID|SEKUNDY.';ans:=array_to_string(sel,'|')||'|'||(b+c);
  when 852 then
   records:='id | signature | outcome | sensor | signed';
   reference:='Słownik: SIG-WRITE oznacza próbę zapisu, SIG-CHECK kontrolę integralności, SIG-EXEC uruchomienie. Potwierdzeniem zakończonego zapisu jest wyłącznie SIG-WRITE + SUCCESS + signed=YES. Licz różne sensory.';
   for i in 1..6 loop
    k:=(i+rot)%6;
    records:=records||chr(10)||concat_ws(' | ',ids[i],case when k in (3,4) then 'SIG-CHECK' when k=5 then 'SIG-EXEC' else 'SIG-WRITE' end,case when k=2 then 'BLOCKED' else 'SUCCESS' end,'S-'||(case when k=0 then a else a+k end),case when k=4 then 'NO' else 'YES' end);
    if k in (0,1) then sel:=array_append(sel,ids[i]);end if;
   end loop;
   rule:='Podaj ID potwierdzonych zapisów rosnąco i liczbę niezależnych sensorów. Format ID|ID|LICZBA.';ans:=array_to_string(sel,'|')||'|2';
  when 853 then
   records:='id | account | session | device | signed | identity_verified';
   reference:='Sesja S-'||tag||' dotyczy konta A-'||a||' i urządzenia D-'||b||'. Ważny ślad ma zgodne trzy identyfikatory oraz signed=YES. Konto i urządzenie nie dowodzą tożsamości osoby bez niezależnego identity_verified=YES.';
   for i in 1..6 loop
    k:=(i+rot)%6;
    records:=records||chr(10)||concat_ws(' | ',ids[i],'A-'||(case when k=2 then a+1 else a end),case when k=3 then 'OTHER' else 'S-'||tag end,'D-'||(case when k=4 then b+1 else b end),case when k=5 then 'NO' else 'YES' end,case when k=2 then 'YES' else 'NO' end);
    if k<2 then sel:=array_append(sel,ids[i]);end if;
   end loop;
   rule:='Podaj dwa ważne ID rosnąco i wniosek SESSION_ONLY lub PERSON_VERIFIED. Nie przypisuj winy na podstawie konta.';ans:=array_to_string(sel,'|')||'|SESSION_ONLY';
  when 854 then
   records:='id | claim | origin | signed | status';
   reference:='Po sprostowaniu uznaj wyłącznie ACTIVE i signed=YES. Wniosek o zapisie wymaga dwóch niezależnych origin potwierdzających WRITE. Wniosek o osobie wymaga osobnego dowodu PERSON. Dla każdej domeny wybierz najmniejsze ID.';
   for i in 1..6 loop
    k:=(i+rot)%6;
    records:=records||chr(10)||concat_ws(' | ',ids[i],case when k=4 then 'PERSON' else 'WRITE' end,'OR-'||(case when k in (0,2) then 1 when k=1 then 2 else k+1 end),case when k=5 then 'NO' else 'YES' end,case when k in (3,4) then 'WITHDRAWN' else 'ACTIVE' end);
   end loop;
   -- Independent source 1 can have a duplicate; take lexically smallest ID.
   select array_agg(x order by x) into sel from (select min(ids[j]) x from generate_series(1,6) j where (j+rot)%6 in (0,1,2) group by case when (j+rot)%6=1 then 2 else 1 end) q;
   rule:='Podaj dwa niezależne ID rosnąco oraz decyzję WRITE_CONFIRMED|PERSON_UNPROVEN.';ans:=array_to_string(sel,'|')||'|WRITE_CONFIRMED|PERSON_UNPROVEN';
  when 861 then
   records:='id | artifact | source | verified';
   families:=array['WINDOWS','LINUX','MACOS'];u:=1+get_byte(h,0)%3;
   paths:=case u when 1 then array['SYSTEM_HIVE','EVTX_HEADER','PREFETCH','JOURNAL','PLIST','EXT_SUPERBLOCK'] when 2 then array['JOURNAL','EXT_SUPERBLOCK','PASSWD_LAYOUT','EVTX_HEADER','PLIST','PREFETCH'] else array['APFS_SUPERBLOCK','PLIST','UNIFIED_LOG','EVTX_HEADER','JOURNAL','PREFETCH'] end;
   reference:='Słownik: SYSTEM_HIVE, EVTX_HEADER, PREFETCH -> WINDOWS; JOURNAL, EXT_SUPERBLOCK, PASSWD_LAYOUT -> LINUX; APFS_SUPERBLOCK, PLIST, UNIFIED_LOG -> MACOS. Dwa różne zweryfikowane źródła wystarczają do wniosku o badanym obrazie. Inne artefakty mogą pochodzić z kopii obcego systemu.';
   for i in 1..6 loop
    k:=1+(i+rot-1)%6;
    records:=records||chr(10)||concat_ws(' | ',ids[i],paths[k],'SRC-'||k,case when k<=2 then 'YES' else 'NO' end);
    if k<=2 then sel:=array_append(sel,ids[i]);end if;
   end loop;
   rule:='Wskaż dwa zweryfikowane ID rosnąco i rodzinę systemu WINDOWS/LINUX/MACOS.';ans:=array_to_string(sel,'|')||'|'||families[u];
  when 862 then
   records:='id | filename | header_file | claimed_type';
   magic:=array['72656766','456c6646696c6500','7f454c46','62706c6973743030','504b0304','25504446'];
   labels:=array['REGF','EVTX','ELF','BPLIST','ZIP','PDF'];
   u:=1+get_byte(h,st+16)%6;
   reference:='Pliki .hex zawierają początkowe bajty jako HEX. Słownik: 72656766=REGF, 456c6646696c6500=EVTX, 7f454c46=ELF, 62706c6973743030=BPLIST, 504b0304=ZIP, 25504446=PDF. Jeden opis jest niezgodny z rzeczywistym nagłówkiem.';
   for i in 1..6 loop
    k:=1+(i+rot-1)%6;id:=ids[i];payload:=magic[k]||lower(substr(tag,1,8));
    packet:=packet||jsonb_build_object('/evidence/'||id||'.hex',payload);
    records:=records||chr(10)||concat_ws(' | ',id,id||'.dat',id||'.hex',case when k=u then labels[1+k%6] else labels[k] end);
    if k=u then ans:=id||'|'||labels[k]||'|'||magic[k];end if;
   end loop;
   rule:='Odczytaj pliki przez cat. Podaj ID błędnego opisu, rzeczywisty typ i pełną sygnaturę z podanego słownika, małe litery HEX. Format ID|TYP|HEX.';
  when 863 then
   records:='id | expected_records | actual_records | retention_expired | signed | collection_gap';
   reference:='Niezgodność wymagająca dalszej analizy: actual_records < expected_records, retention_expired=NO, signed=YES i collection_gap=NO. Sama luka nie dowodzi celowego usunięcia.';
   score:=0;
   for i in 1..6 loop
    k:=(i+rot)%6;u:=a+k;v:=case when k=2 then u else u-b-k end;
    records:=records||chr(10)||concat_ws(' | ',ids[i],u,v,case when k=3 then 'YES' else 'NO' end,case when k=4 then 'NO' else 'YES' end,case when k=5 then 'YES' else 'NO' end);
    if k<2 then sel:=array_append(sel,ids[i]);score:=score+u-v;end if;
   end loop;
   rule:='Podaj dwa ID wymagające dalszej analizy, sumę brakujących rekordów i decyzję INVESTIGATE, bez przypisywania zamiaru. Format ID|ID|LICZBA|INVESTIGATE.';ans:=array_to_string(sel,'|')||'|'||score||'|INVESTIGATE';
  when 864 then
   records:='id | claim | evidence | verified | scope';
   reference:='Raport ma trzy kategorie: CONFIRMED dla zweryfikowanego dowodu bezpośredniego w zakresie CASE; TENTATIVE dla pośredniego dowodu w zakresie CASE; EXCLUDE dla braku weryfikacji lub zakresu OTHER. Podaj po jednym reprezentancie każdej kategorii: najmniejsze ID.';
   for i in 1..6 loop
    k:=(i+rot)%6;
    records:=records||chr(10)||concat_ws(' | ',ids[i],'OS-'||k,case when k in (1,3) then 'INDIRECT' else 'DIRECT' end,case when k=4 then 'NO' else 'YES' end,case when k=5 then 'OTHER' else 'CASE' end);
   end loop;
   ans:=(select min(ids[j]) from generate_series(1,6) j where (j+rot)%6 in (0,2))||'|'||(select min(ids[j]) from generate_series(1,6) j where (j+rot)%6 in (1,3))||'|'||(select min(ids[j]) from generate_series(1,6) j where (j+rot)%6 in (4,5));
   rule:='Format CONFIRMED_ID|TENTATIVE_ID|EXCLUDE_ID. Kolejność kategorii jest obowiązkowa.';
  when 871 then
   records:='id | capability | mode | verified | scope | weight_kg';
   reference:='Zestaw musi zawierać dokładnie jedno narzędzie LOG i jedno HASH, oba RO, verified=YES, scope=CASE. Wybierz najlżejszą parę.';
   best:=9999;bestpair:='';vals:='{}';kinds:='{}';
   for i in 1..6 loop
    k:=(i+rot)%6;u:=c+k;vals[i]:=u;kinds[i]:=case when k in (0,2,4) then 'LOG' else 'HASH' end;
    records:=records||chr(10)||concat_ws(' | ',ids[i],kinds[i],case when k=2 then 'RW' else 'RO' end,case when k=3 then 'NO' else 'YES' end,case when k in (4,5) then 'OTHER' else 'CASE' end,u);
    if k=0 then sel[1]:=ids[i];elsif k=1 then sel[2]:=ids[i];end if;
   end loop;
   rule:='Podaj ID LOG, ID HASH i łączną masę. Format ID|ID|KG.';ans:=array_to_string(sel,'|')||'|'||(2*c+1);
  when 872 then
   records:='id | path | length | manifest_sha256';
   reference:='Porównaj rzeczywiste SHA-256 pakietów z manifestem. Dokładnie dwa pakiety mają błędne skróty, lecz prawidłowy rozmiar. Nie uruchamiaj pakietów; wszystkie są nieszkodliwymi plikami tekstowymi.';
   for i in 1..6 loop
    k:=(i+rot)%6;payload:='KIT/'||tag||'/'||i||'/'||a;digest:=encode(sha256(convert_to(payload,'UTF8')),'hex');
    packet:=packet||jsonb_build_object('/evidence/'||ids[i]||'.pkg',payload);
    records:=records||chr(10)||concat_ws(' | ',ids[i],'/evidence/'||ids[i]||'.pkg',octet_length(payload),case when k in (1,4) then repeat('0',64) else digest end);
    if k in (1,4) then sel:=array_append(sel,ids[i]||'|'||digest);end if;
   end loop;
   rule:='Użyj sha256sum i stat. Podaj oba ID i ich rzeczywiste skróty w kolejności ID: ID|SHA256|ID|SHA256.';ans:=array_to_string(sel,'|');
  when 873 then
   records:='id | task | duration | predecessor | authorised';
   reference:='Plan zawiera autoryzowane czynności A,B,C,D. A rozpoczyna się w t=0; B i C po A, równolegle; D po obu B i C. Odrzuć zadania bez zgody. Oblicz czas krytyczny i ścieżkę ID. W razie remisu wybierz B.';
   vals:=array[c,b,b+1+(a%5),c+2,b+4,c+1];
   for i in 1..6 loop
    k:=1+(i+rot-1)%6;
    records:=records||chr(10)||concat_ws(' | ',ids[i],(array['A','B','C','D','E','F'])[k],vals[k],(array['NONE','A','A','B+C','NONE','D'])[k],case when k<=4 then 'YES' else 'NO' end);
    if k<=4 then sel[k]:=ids[i];end if;
   end loop;
   rule:='Podaj ID ścieżki krytycznej i czas zakończenia: ID|ID|ID|MINUTY.';ans:=concat_ws('|',sel[1],sel[3],sel[4],vals[1]+vals[3]+vals[4]);
  when 874 then
   records:='id | test | expected | actual | independent | signed';
   reference:='Odbiór wymaga zgodności expected=actual, independent=YES i signed=YES. Ważna niezależna porażka oznacza HOLD. Własny test dostawcy nie jest niezależnym odbiorem.';
   for i in 1..6 loop
    k:=(i+rot)%6;u:=a+k;v:=case when k in (2,4) then u+1 else u end;
    records:=records||chr(10)||concat_ws(' | ',ids[i],'T-'||k,u,v,case when k=3 then 'NO' else 'YES' end,case when k=5 then 'NO' else 'YES' end);
    if k in (2,4) then sel:=array_append(sel,ids[i]);end if;
   end loop;
   rule:='Podaj dwa ID ważnych niezależnych porażek rosnąco i decyzję HOLD.';ans:=array_to_string(sel,'|')||'|HOLD';
  end case;
  if ans is null or ans='' then raise exception 'Missing answer %/%',m,st;end if;
  packet:=packet||jsonb_build_object('/evidence/'||st||'-records.txt',records,'/evidence/'||st||'-reference.txt',reference,'/evidence/brief-'||st||'.txt',rule);
  result:=result||jsonb_build_object(case when st=1 then 'files' else 'stage'||st end,packet);answers:=array_append(answers,ans);
 end loop;
 return result||jsonb_build_object('answers',answers,'review','Wniosek musi wynikać z ważnych dowodów, a nie z deklaracji, nazw lub przypuszczeń. Raporty: '||array_to_string(answers,' → '));
end $$;
revoke all on function agc_ctf_private.forensic_verdict_case(integer,text) from public,anon,authenticated;
do $wire$
declare r record; target regprocedure; def text;
begin
 for r in select * from(values ('console_case','if m between 82 and 84 then','if m between 85 and 87 then return agc_ctf_private.forensic_verdict_case(m,secret);end if; if m between 82 and 84 then'),
('shadow_case','between 44 and 84','between 44 and 87'),
('agc_ctf','between 13 and 84','between 13 and 87'),
('agc_ctf','between 26 and 84','between 26 and 87'),
('agc_ctf','between 76 and 84','between 76 and 87'),
('agc_ctf_help','between 26 and 84','between 26 and 87'),
('agc_ctf_operation_stage','between 13 and 84','between 13 and 87'),
('agc_ctf_operation_stage','79,80,81,82,83,84 then','79,80,81,82,83,84,85,86,87 then'),
('agc_ctf_operation_stage','between 76 and 84','between 76 and 87'),
('agc_ctf_stage_catalog','between 2 and 84','between 2 and 87'),
('agc_ctf_foundation_report','between 1 and 84','between 1 and 87'),
('record_assessment_stage','between 1 and 84','between 1 and 87'),
('campaign_score','between 76 and 84','between 76 and 87'),
('agc_ctf_help','when 82 then (array[','when 85 then (array[''Śledź wyłącznie podpisane obserwacje.'',''Odróżnij próbę od sukcesu.'',''Konto nie jest tożsamością osoby.'',''Wycofane źródło nie potwierdza wniosku.''])[lvl] when 86 then (array[''Porównaj niezależne artefakty.'',''Odczytaj początkowe bajty pliku.'',''Luka nie dowodzi celowego usunięcia.'',''Rozdziel dowód bezpośredni i pośredni.''])[lvl] when 87 then (array[''Wybierz RO, zakres CASE i potwierdzoną weryfikację.'',''Policz rzeczywiste skróty pakietów.'',''Wyznacz najdłuższą ścieżkę zależności.'',''Ważna niezależna porażka blokuje odbiór.''])[lvl] when 82 then (array[')) p(fn,old,new) loop
 select oid::regprocedure into strict target from pg_proc where pronamespace='agc_ctf_private'::regnamespace and proname=r.fn;
 def:=pg_get_functiondef(target);if strpos(def,r.old)=0 then raise exception 'Unexpected definition of %: %',target,r.old;end if;execute replace(def,r.old,r.new);
 end loop;
end $wire$;
insert into agc_ctf_private.operation_catalog(mission,title,difficulty,ready) values (85,'Causal Verdict',9,false),(86,'Artifact Compass',8,false),(87,'Field Toolkit',9,false);
insert into agc_ctf_private.nice_statement_220 values ('K0817','Knowledge of event correlation tools and techniques'),('S0856','Skill in performing digital evidence analysis'),('S0627','Skill in reading signatures'),('T1350','Perform continuous monitoring of system activity'),('T2024','Present factual causality to support attribution of criminal activity'),('T1325','Document digital evidence'),('K0744','Knowledge of operating system (OS) systems and software'),('K0923','Knowledge of operating system structures and internals'),('S0860','Skill in performing file system forensic analysis'),('K0852','Knowledge of anti-forensics tools and techniques'),('S0612','Skill in performing digital forensics analysis'),('T1301','Report forensic artifacts indicative of a particular operating system'),('T1949','Establish system-level reporting categories'),('K0810','Knowledge of deployable forensics principles and practices'),('T1383','Utilize deployable forensics toolkit'),('T1229','Maintain deployable cyber defense audit toolkits'),('S0589','Skill in preserving digital evidence integrity'),('K1092','Knowledge of digital forensics tools and techniques'),('K0772','Knowledge of systems testing and evaluation tools and techniques') on conflict do nothing;
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (85,1,'nice','K0817','causal-verdict-1',1,10,9),
(85,1,'nice','S0856','causal-verdict-1',1,10,9),
(85,1,'ecsf','knowledge:Digital forensics analysis procedures','causal-verdict-1',1,10,9),
(85,2,'nice','S0627','causal-verdict-2',1,10,9),
(85,2,'nice','T1350','causal-verdict-2',1,10,9),
(85,2,'ecsf','tasks:Identify, recover, extract, document and analyse digital evidence','causal-verdict-2',1,10,9),
(85,3,'nice','T2024','causal-verdict-3',1,10,9),
(85,3,'nice','T1325','causal-verdict-3',1,10,9),
(85,3,'ecsf','skills:Explain and present digital evidence in a simple, straightforward and easy to understand way','causal-verdict-3',1,10,9),
(85,4,'nice','T2024','causal-verdict-4',1,10,9),
(85,4,'ecsf','tasks:Systematically and deterministic document, report and present digital forensic analysis findings and results','causal-verdict-4',1,10,9),
(86,1,'nice','K0744','artifact-compass-1',1,10,8),
(86,1,'nice','K0923','artifact-compass-1',1,10,8),
(86,1,'ecsf','knowledge:Operating systems security','artifact-compass-1',1,10,8),
(86,2,'nice','S0627','artifact-compass-2',1,10,8),
(86,2,'nice','S0860','artifact-compass-2',1,10,8),
(86,2,'ecsf','tasks:Identify, recover, extract, document and analyse digital evidence','artifact-compass-2',1,10,8),
(86,3,'nice','K0852','artifact-compass-3',1,10,8),
(86,3,'nice','S0612','artifact-compass-3',1,10,8),
(86,3,'ecsf','knowledge:Digital forensics analysis procedures','artifact-compass-3',1,10,8),
(86,4,'nice','T1301','artifact-compass-4',1,10,8),
(86,4,'nice','T1949','artifact-compass-4',1,10,8),
(86,4,'ecsf','tasks:Systematically and deterministic document, report and present digital forensic analysis findings and results','artifact-compass-4',1,10,8),
(87,1,'nice','K0810','field-toolkit-1',1,10,9),
(87,1,'nice','T1383','field-toolkit-1',1,10,9),
(87,1,'ecsf','tasks:Select and customise forensics testing, analysing and reporting techniques','field-toolkit-1',1,10,9),
(87,2,'nice','T1229','field-toolkit-2',1,10,9),
(87,2,'nice','S0589','field-toolkit-2',1,10,9),
(87,2,'ecsf','tasks:Preserve and protect digital evidence and make it available to authorised stakeholders','field-toolkit-2',1,10,9),
(87,3,'nice','K1092','field-toolkit-3',1,10,9),
(87,3,'nice','S0612','field-toolkit-3',1,10,9),
(87,3,'ecsf','tasks:Identify, recover, extract, document and analyse digital evidence','field-toolkit-3',1,10,9),
(87,4,'nice','K0772','field-toolkit-4',1,10,9),
(87,4,'nice','T1325','field-toolkit-4',1,10,9),
(87,4,'ecsf','knowledge:Testing procedures','field-toolkit-4',1,10,9),
(87,4,'ecsf','tasks:Audit conformity with cybersecurity-related applicable standards','field-toolkit-4',1,10,9);
do $test$
declare m int;i int;st int;x jsonb;y jsonb;a jsonb;b jsonb;
begin
 for m in 85..87 loop
  for i in 1..128 loop
   x:=agc_ctf_private.forensic_verdict_case(m,'qa-'||i);y:=agc_ctf_private.forensic_verdict_case(m,'other-'||i);
   if jsonb_array_length(x->'answers')<>4 then raise exception 'Stage count';end if;
   a:=x->'files';
   for st in 2..4 loop
    b:=x->('stage'||st);
    if b is null or exists(select 1 from jsonb_object_keys(b) k where a ? k) then raise exception 'Stage overlap';end if;
    a:=a||b;
   end loop;
   for st in 0..3 loop
    if x->'answers'->>st=y->'answers'->>st then raise exception 'Cross identity collision';end if;
   end loop;
  end loop;
 end loop;
end $test$;
