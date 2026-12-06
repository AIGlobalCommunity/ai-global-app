-- Synthetic cases. No external systems or live devices are accessed.
create function agc_ctf_private.evidence_command_case(m integer, secret text) returns jsonb
language plpgsql immutable strict set search_path='' as $$
declare
 h bytea:=sha256(convert_to(secret||':evidence-command:'||m,'UTF8')); tag text:=upper(substr(encode(h,'hex'),1,12));
 a int;b int;c int;st int;i int;k int;rot int;id text;ids text[];ans text;rule text;reference text;records text;packet jsonb;result jsonb:='{}';answers text[]:='{}';
 vals int[];lo int[];hi int[];bytes int[];priority int[];best int;bestpair text;score int;capacity int;u int;v int;
 chunks text[];payload text;digest text;choice text;sel text[];
begin
 if m not between 82 and 84 then raise exception 'Unsupported evidence command';end if;
 for st in 1..4 loop
  a:=100+get_byte(h,st);b:=10+get_byte(h,st+4)%30;c:=5+get_byte(h,st+8)%12;rot:=get_byte(h,st+12)%6;
  ids:='{}';packet:='{}';sel:='{}'; for i in 1..6 loop ids[i]:='X'||tag||'-'||st||'-'||i;end loop;
  case 10*m+st
  when 821 then
   records:='id | local_s | offset_s | uncertainty_s';
   -- Six events, with a deliberately ambiguous overlap between the two middle events.
   vals:=array[a,a+2,a+15,a+17,a+32,a+48];lo:='{}';hi:='{}';
   for i in 1..6 loop
    k:=1+(i+rot-1)%6;u:=b+k;v:=case when k in (3,4) then 4 else 0 end;
    lo[i]:=vals[k]-v;hi[i]:=vals[k]+v;
    records:=records||chr(10)||concat_ws(' | ',ids[i],vals[k]+u,u,v);
   end loop;
   reference:='UTC = local_s - offset_s. Przedział [UTC-uncertainty_s, UTC+uncertainty_s] jest domknięty. Zdarzenie A jest na pewno przed B tylko gdy max(A)<min(B).';
   rule:='Podaj ID najwcześniejszego zdarzenia, następnie oba ID nakładających się przedziałów rosnąco alfabetycznie, potem ID najpóźniejszego. Format ID|ID|ID|ID.';
   -- Earliest event at a; ambiguous pair at a+15/a+17, last a+48.
   ans:=ids[1+(6-rot)%6]||'|'||(select string_agg(ids[j],'|' order by ids[j]) from generate_series(1,6) j where lo[j] in (a+11,a+13))||'|'||ids[1+(5-rot+6)%6];
  when 822 then
   records:='id | source | destination | verdict | bytes | session';
   reference:='Badana sesja S-'||tag||' dotyczy hosta H-'||a||' i serwera D-'||b||'. Do wyniku włącz tylko ACCEPTED z obu właściwych końców i sesji. BLOCKED nie potwierdza transferu.';
   score:=0;
   for i in 1..6 loop
    k:=(i+rot)%6;u:=100+get_byte(h,st+i)%80;
    records:=records||chr(10)||concat_ws(' | ',ids[i],'H-'||(case when k=3 then a+1 else a end),'D-'||(case when k=4 then b+1 else b end),case when k=2 then 'BLOCKED' else 'ACCEPTED' end,u,case when k=5 then 'OTHER' else 'S-'||tag end);
    if k in (0,1) then sel:=array_append(sel,ids[i]);score:=score+u;end if;
   end loop;
   rule:='Ustal które transfery potwierdzają ruch badanej sesji. Raport ID1|ID2|SUMA_BAJTÓW, ID rosnąco.';ans:=array_to_string(sel,'|')||'|'||score;
  when 823 then
   records:='id | origin | signed | observation';
   reference:='Dla potwierdzenia TRANSFER potrzebne są co najmniej dwa różne origin z signed=YES. Przedruk nie jest niezależnym źródłem. Dla każdej domeny wybierz najmniejsze ID ważnej obserwacji.';
   vals:=array[1,1,2,2,3,4];
   for i in 1..6 loop
    k:=1+(i+rot-1)%6;
    records:=records||chr(10)||concat_ws(' | ',ids[i],'SRC-'||vals[k],case when k=5 then 'NO' else 'YES' end,case when k=6 then 'DENIED' else 'TRANSFER' end);
   end loop;
   sel:=array(select ids[min(j)] from generate_series(1,6) j where 1+(j+rot-1)%6<=4 group by vals[1+(j+rot-1)%6] order by min(j));
   rule:='Podaj reprezentantów niezależnych źródeł w kolejności ID, następnie liczbę domen i decyzję CONFIRMED albo UNCONFIRMED. Format ID|ID|LICZBA|DECYZJA.';
   ans:=array_to_string(sel,'|')||'|2|CONFIRMED';
  when 824 then
   records:='id | lower_utc | upper_utc | signed | status';
   reference:='Otrzymano sprostowanie. Zastępuje ono stare oszacowanie, ale tylko dla podpisanych zapisów ACTIVE. Wyznacz część wspólną wszystkich ważnych przedziałów (max dolnych i min górnych).';
   lo:='{}';hi:='{}';
   for i in 1..6 loop
    k:=(i+rot)%6;u:=a+k;v:=a+20-k;
    if k=4 then u:=a+40;v:=a+45;end if;
    if k=5 then u:=a-30;v:=a-25;end if;
    records:=records||chr(10)||concat_ws(' | ',ids[i],u,v,case when k=4 then 'NO' else 'YES' end,case when k=5 then 'WITHDRAWN' else 'ACTIVE' end);
    if k<4 then sel:=array_append(sel,ids[i]);lo:=array_append(lo,u);hi:=array_append(hi,v);end if;
   end loop;
   rule:='Podaj dolną i górną granicę części wspólnej oraz jej długość w sekundach (górna minus dolna). Format LOWER|UPPER|DURATION.';
   u:=(select max(x) from unnest(lo) x);v:=(select min(x) from unnest(hi) x);ans:=concat_ws('|',u,v,v-u);
  when 831 then
   records:='id | zone | serial | device | authority';
   reference:='Mandat obejmuje strefę ALFA, numery SN-'||a||' i SN-'||(a+1)||', urządzenia LAPTOP lub USB, wyłącznie authority=YES. Drukarka nie wchodzi w zakres.';
   for i in 1..6 loop
    k:=(i+rot)%6;
    records:=records||chr(10)||concat_ws(' | ',ids[i],case when k=2 then 'BRAVO' else 'ALFA' end,'SN-'||(case when k=3 then a+7 else a+k%2 end),case when k=4 then 'PRINTER' when k%2=0 then 'LAPTOP' else 'USB' end,case when k=5 then 'NO' else 'YES' end);
    if k<2 then sel:=array_append(sel,ids[i]);end if;
   end loop;
   rule:='Wskaż urządzenia dopuszczone do zabezpieczenia. Format dwa ID rosnąco oddzielone |.';ans:=array_to_string(sel,'|');
  when 832 then
   records:='id | action | state_preserved | network_isolated | approved | minutes';
   reference:='Syntetyczne stanowisko z aktywnym podejrzanym procesem. Zatwierdzona procedura wymaga izolacji sieci z zachowaniem stanu, bez wyłączania zasilania. Wybierz najszybszy zatwierdzony wariant spełniający oba warunki.';
   best:=9999;bestpair:='';
   for i in 1..6 loop
    k:=(i+rot)%6;u:=b+k*3;
    records:=records||chr(10)||concat_ws(' | ',ids[i],case when k=2 then 'POWER_OFF' when k=3 then 'OBSERVE' when k=4 then 'UNAPPROVED' else 'ISOLATE' end,case when k=2 then 'NO' else 'YES' end,case when k=3 then 'NO' else 'YES' end,case when k=4 then 'NO' else 'YES' end,u);
    if k in (0,1,5) and u<best then best:=u;bestpair:=ids[i];end if;
   end loop;
   rule:='Podaj ID akcji i czas jako ID|MINUTY.';ans:=bestpair||'|'||best;
  when 833 then
   records:='id | weight_kg | priority | sealed';
   capacity:=b+20;bytes:=array[capacity/2,capacity/2+1,capacity/3,capacity/3+2,capacity-2,capacity/4];
   priority:=array[9,11,8,7,30,4];best:=-1;bestpair:='';
   reference:='Dozwolone są dokładnie dwa zaplombowane pakiety, razem maks. '||capacity||' kg. Maksymalizuj sumę priorytetów. Przy remisie wybierz alfabetycznie najmniejszą parę ID.';
   lo:='{}';hi:='{}';vals:='{}';
   for i in 1..6 loop
    k:=1+(i+rot-1)%6;lo[i]:=bytes[k];hi[i]:=priority[k]+c;vals[i]:=case when k=5 then 0 else 1 end;
    records:=records||chr(10)||concat_ws(' | ',ids[i],lo[i],hi[i],case when vals[i]=1 then 'YES' else 'NO' end);
   end loop;
   for i in 1..5 loop for k in i+1..6 loop
    if vals[i]=1 and vals[k]=1 and lo[i]+lo[k]<=capacity then
     score:=hi[i]+hi[k];choice:=ids[i]||'|'||ids[k];
     if score>best or (score=best and choice<bestpair) then best:=score;bestpair:=choice;u:=lo[i]+lo[k];end if;
    end if;
   end loop;end loop;
   rule:='Podaj ID1|ID2|ŁĄCZNA_MASA|ŁĄCZNY_PRIORYTET.';ans:=bestpair||'|'||u||'|'||best;
  when 834 then
   records:='id | manifest | seal | holder | signed';
   reference:='Depozyt może przyjąć tylko pakiety z manifestem M-'||tag||', plomba INTACT, holder=VAULT, signed=YES. Resztę zatrzymaj w kontrolowanym miejscu do wyjaśnienia.';
   for i in 1..6 loop
    k:=(i+rot)%6;
    records:=records||chr(10)||concat_ws(' | ',ids[i],case when k=2 then 'OTHER' else 'M-'||tag end,case when k=3 then 'BROKEN' else 'INTACT' end,case when k=4 then 'GUEST' else 'VAULT' end,case when k=5 then 'NO' else 'YES' end);
    if k<2 then sel:=array_append(sel,ids[i]);end if;
   end loop;
   rule:='Podaj ID prawidłowych pokwitowań rosnąco, liczbę zatrzymanych i decyzję HOLD_REST. Format ID|ID|LICZBA|DECYZJA.';ans:=array_to_string(sel,'|')||'|4|HOLD_REST';
  when 841 then
   records:='id | format | read_only | verified | scope | minutes';
   reference:='Nakaz obejmuje logiczny eksport LOG. Użyj tylko zweryfikowanego narzędzia RO z zakresem CASE; wybierz najkrótszy czas.';
   best:=9999;bestpair:='';
   for i in 1..6 loop
    k:=(i+rot)%6;u:=b+k*2;
    records:=records||chr(10)||concat_ws(' | ',ids[i],case when k=2 then 'IMAGE' else 'LOG' end,case when k=3 then 'NO' else 'YES' end,case when k=4 then 'NO' else 'YES' end,case when k=5 then 'ALL' else 'CASE' end,u);
    if k<2 and u<best then best:=u;bestpair:=ids[i];end if;
   end loop;
   rule:='Podaj ID narzędzia i czas jako ID|MINUTY.';ans:=bestpair||'|'||best;
  when 842 then
   records:='id | offset | length | approved | file';
   reference:='Odtwórz strumień o długości 24 bajtów, offsety 0,6,12,18. Dopuszczone fragmenty mają approved=YES. Zignoruj duplikaty odrzucone przez rejestr.';
   chunks:=array[substr(tag,1,6),substr(tag,7,6),lpad(a::text,6,'0'),lpad(b::text,6,'0')];payload:=array_to_string(chunks,'');sel:='{}';vals:='{}';
   for i in 1..6 loop
    k:=1+(i+rot-1)%6;id:=ids[i];u:=case when k<=4 then k-1 else k-5 end;
    packet:=packet||jsonb_build_object('/evidence/'||id||'.part',case when k<=4 then chunks[k] else 'REJECT' end);
    records:=records||chr(10)||concat_ws(' | ',id,u*6,6,case when k<=4 then 'YES' else 'NO' end,id||'.part');
    if k<=4 then sel[k]:=id;end if;
   end loop;
   rule:='Użyj cat lub joinfiles w kolejności offsetów. Podaj cztery ID w kolejności od początku strumienia, następnie pełny tekst 24 bajtów. Format ID|ID|ID|ID|TEKST.';ans:=array_to_string(sel,'|')||'|'||payload;
  when 843 then
   records:='id | path | length | manifest_sha256';
   reference:='Porównaj rozmiar i skrót rzeczywistych plików z manifestem. Dokładnie jedna próbka ma błędny skrót przy poprawnym rozmiarze. Nie kopiuj wartości z manifestu.';
   for i in 1..6 loop
    k:=(i+rot)%6;payload:='ACQ-'||tag||'-'||st||'-'||i||'-'||a;
    digest:=encode(sha256(convert_to(payload,'UTF8')),'hex');
    packet:=packet||jsonb_build_object('/evidence/'||ids[i]||'.log',payload);
    records:=records||chr(10)||concat_ws(' | ',ids[i],'/evidence/'||ids[i]||'.log',octet_length(payload),case when k=2 then repeat('0',64) else digest end);
    if k=2 then ans:=ids[i]||'|'||digest;end if;
   end loop;
   rule:='Użyj sha256sum i stat. Podaj ID błędnej próbki oraz jej rzeczywisty SHA-256. Format ID|SHA256.';
  when 844 then
   records:='id | domain | encrypted | immutable | days | capacity_gb';
   reference:='Wybierz dokładnie dwa magazyny z różnych domen, encrypted=YES, immutable=YES, retencja co najmniej 30 dni, każdy o pojemności co najmniej '||b||' GB. Maksymalizuj sumę dni. Remis: najmniejsza para ID.';
   lo:='{}';hi:='{}';vals:='{}';best:=-1;bestpair:='';
   for i in 1..6 loop
    k:=(i+rot)%6;lo[i]:=case when k in (0,1) then 1 when k=2 then 2 else 3 end;hi[i]:=30+c+k*3;vals[i]:=case when k<3 then 1 else 0 end;
    records:=records||chr(10)||concat_ws(' | ',ids[i],'D'||lo[i],case when k=3 then 'NO' else 'YES' end,case when k=4 then 'NO' else 'YES' end,hi[i],case when k=5 then b-1 else b+10 end);
   end loop;
   for i in 1..5 loop for k in i+1..6 loop
    if vals[i]=1 and vals[k]=1 and lo[i]<>lo[k] then
     score:=hi[i]+hi[k];choice:=ids[i]||'|'||ids[k];if score>best or (score=best and choice<bestpair) then best:=score;bestpair:=choice;end if;
    end if;
   end loop;end loop;
   rule:='Podaj ID1|ID2|SUMA_DNI (rosnąco ID).';ans:=bestpair||'|'||best;
  end case;
  if ans is null or ans='' then raise exception 'Missing answer %/%',m,st;end if;
  packet:=packet||jsonb_build_object('/evidence/'||st||'-records.txt',records,'/evidence/'||st||'-reference.txt',reference,'/evidence/brief-'||st||'.txt',rule);
  result:=result||jsonb_build_object(case when st=1 then 'files' else 'stage'||st end,packet);answers:=array_append(answers,ans);
 end loop;
 return result||jsonb_build_object('answers',answers,'review','Przeanalizuj źródła, ograniczenia i rzeczywiste pliki. Raporty referencyjne: '||array_to_string(answers,' → '));
end $$;
revoke all on function agc_ctf_private.evidence_command_case(integer,text) from public,anon,authenticated;
do $wire$
declare r record; target regprocedure; def text;
begin
 for r in select * from(values ('console_case','if m between 79 and 81 then','if m between 82 and 84 then return agc_ctf_private.evidence_command_case(m,secret);end if; if m between 79 and 81 then'),
('shadow_case','between 44 and 81','between 44 and 84'),
('agc_ctf','between 13 and 81','between 13 and 84'),
('agc_ctf','between 26 and 81','between 26 and 84'),
('agc_ctf','between 76 and 81','between 76 and 84'),
('agc_ctf_help','between 26 and 81','between 26 and 84'),
('agc_ctf_operation_stage','between 13 and 81','between 13 and 84'),
('agc_ctf_operation_stage','74,75,76,77,78,79,80,81 then','74,75,76,77,78,79,80,81,82,83,84 then'),
('agc_ctf_operation_stage','between 76 and 81','between 76 and 84'),
('agc_ctf_stage_catalog','between 2 and 81','between 2 and 84'),
('agc_ctf_foundation_report','between 1 and 81','between 1 and 84'),
('record_assessment_stage','between 1 and 81','between 1 and 84'),
('campaign_score','between 76 and 81','between 76 and 84')) p(fn,old,new) loop
 select oid::regprocedure into strict target from pg_proc where pronamespace='agc_ctf_private'::regnamespace and proname=r.fn;
 def:=pg_get_functiondef(target);if strpos(def,r.old)=0 then raise exception 'Unexpected definition of %: %',target,r.old;end if;execute replace(def,r.old,r.new);
 end loop;
end $wire$;
insert into agc_ctf_private.operation_catalog(mission,title,difficulty,ready) values (82,'Temporal Nexus',9,false),(83,'Seizure Command',9,false),(84,'Evidence Assembly',9,false);
insert into agc_ctf_private.nice_statement_220 values ('T0173','Perform timeline analysis'),('S0794','Skill in establishing timelines'),('T1192','Conduct analysis of computer network attacks'),('K0817','Knowledge of event correlation tools and techniques'),('S0482','Skill in performing forensic data analysis'),('S0856','Skill in performing digital evidence analysis'),('T1325','Document digital evidence'),('T2015','Collect devices containing digital evidence'),('K0787','Knowledge of computer peripherals'),('K0795','Knowledge of digital evidence seizure policies and procedures'),('S0549','Skill in containing malware'),('K1012','Knowledge of malware characteristics'),('K1154','Knowledge of digital evidence packaging tools and techniques'),('S0609','Skill in transporting digital evidence'),('K1115','Knowledge of Chain of Custody (CoC) processes and procedures'),('T2017','Acquire digital evidence'),('K1092','Knowledge of digital forensics tools and techniques'),('K1152','Knowledge of digital evidence extraction tools and techniques'),('S0608','Skill in processing digital evidence'),('S0491','Skill in processing digital forensic data'),('S0589','Skill in preserving digital evidence integrity'),('S0605','Skill in storing digital evidence'),('K0796','Knowledge of digital evidence preservation policies and procedures') on conflict do nothing;
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (82,1,'nice','T0173','temporal-nexus-1',1,10,9),
(82,1,'nice','S0794','temporal-nexus-1',1,10,9),
(82,1,'ecsf','knowledge:Digital forensics analysis procedures','temporal-nexus-1',1,10,9),
(82,2,'nice','T1192','temporal-nexus-2',1,10,9),
(82,2,'nice','K0817','temporal-nexus-2',1,10,9),
(82,2,'ecsf','knowledge:Computer networks security','temporal-nexus-2',1,10,9),
(82,3,'nice','S0482','temporal-nexus-3',1,10,9),
(82,3,'nice','S0856','temporal-nexus-3',1,10,9),
(82,3,'ecsf','tasks:Identify, recover, extract, document and analyse digital evidence','temporal-nexus-3',1,10,9),
(82,4,'nice','T1325','temporal-nexus-4',1,10,9),
(82,4,'ecsf','tasks:Systematically and deterministic document, report and present digital forensic analysis findings and results','temporal-nexus-4',1,10,9),
(83,1,'nice','T2015','seizure-command-1',1,10,9),
(83,1,'nice','K0787','seizure-command-1',1,10,9),
(83,1,'nice','K0795','seizure-command-1',1,10,9),
(83,1,'ecsf','tasks:Inspect environments for evidence of unauthorised and unlawful actions','seizure-command-1',1,10,9),
(83,2,'nice','S0549','seizure-command-2',1,10,9),
(83,2,'nice','K1012','seizure-command-2',1,10,9),
(83,2,'ecsf','knowledge:Computer networks security','seizure-command-2',1,10,9),
(83,3,'nice','K1154','seizure-command-3',1,10,9),
(83,3,'nice','S0609','seizure-command-3',1,10,9),
(83,3,'ecsf','tasks:Preserve and protect digital evidence and make it available to authorised stakeholders','seizure-command-3',1,10,9),
(83,4,'nice','K1115','seizure-command-4',1,10,9),
(83,4,'nice','T1325','seizure-command-4',1,10,9),
(83,4,'ecsf','tasks:Systematically and deterministic document, report and present digital forensic analysis findings and results','seizure-command-4',1,10,9),
(84,1,'nice','T2017','evidence-assembly-1',1,10,9),
(84,1,'nice','K1092','evidence-assembly-1',1,10,9),
(84,1,'nice','K1152','evidence-assembly-1',1,10,9),
(84,1,'ecsf','tasks:Select and customise forensics testing, analysing and reporting techniques','evidence-assembly-1',1,10,9),
(84,2,'nice','S0608','evidence-assembly-2',1,10,9),
(84,2,'nice','S0491','evidence-assembly-2',1,10,9),
(84,2,'ecsf','tasks:Identify, recover, extract, document and analyse digital evidence','evidence-assembly-2',1,10,9),
(84,3,'nice','S0589','evidence-assembly-3',1,10,9),
(84,3,'nice','S0856','evidence-assembly-3',1,10,9),
(84,3,'ecsf','skills:Collect information while preserving its integrity','evidence-assembly-3',1,10,9),
(84,4,'nice','S0605','evidence-assembly-4',1,10,9),
(84,4,'nice','K0796','evidence-assembly-4',1,10,9),
(84,4,'ecsf','tasks:Preserve and protect digital evidence and make it available to authorised stakeholders','evidence-assembly-4',1,10,9);
do $test$
declare m int;i int;st int;x jsonb;y jsonb;a jsonb;b jsonb;
begin
 for m in 82..84 loop
  for i in 1..128 loop
   x:=agc_ctf_private.evidence_command_case(m,'qa-'||i);y:=agc_ctf_private.evidence_command_case(m,'other-'||i);
   if jsonb_array_length(x->'answers')<>4 then raise exception 'Stage count';end if;
   a:=x->'files';
   for st in 2..4 loop
    b:=x->('stage'||st);
    if b is null or exists(select 1 from jsonb_object_keys(b) k where a ? k) then raise exception 'Stage overlap';end if;
    a:=a||b;
   end loop;
   -- Identity-linked answers must differ; purely numerical stage 824 is independently computed.
   if x->'answers'->>0=y->'answers'->>0 or x->'answers'->>1=y->'answers'->>1 then raise exception 'Cross identity collision';end if;
  end loop;
 end loop;
end $test$;
