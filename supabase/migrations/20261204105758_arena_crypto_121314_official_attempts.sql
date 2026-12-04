create function agc_ctf_private.crypto_cr012(seed text) returns jsonb language plpgsql immutable strict set search_path='' as $f$
declare h bytea:=sha256(convert_to(seed||':cr012-reconcile','UTF8')); t text:=lpad((20+get_byte(h,0))::text,3,'0'); rev int:=100+get_byte(h,1); mask int:=(array[3,5,6,9,10,12])[1+get_byte(h,2)%6]; first_a boolean:=get_byte(h,3)%2=0; turn int:=get_byte(h,4)%3; expected text:='R-'||upper(substr(encode(h,'hex'),11,6)); measured text; receipt text; title text[]:=array['Temat','Nazwy SAN','Wystawca','Profil','Numer seryjny','Host OCSP']; values_a text[]; values_b text[]; diffs text[]:='{}'; edits text[]:='{}'; table_rows text[]:='{}'; auth_rows text[]:='{}'; i int; pick text; other text; f text; different boolean; answer text;
begin
 values_a:=array['svc'||t||'.example','api'||t||'.example,auth'||t||'.example','CA-NORTH','BASELINE',rev::text,'ocsp-east.example'];
 values_b:=array['portal'||t||'.example',case when (mask&1)>0 then ' AUTH'||t||'.EXAMPLE, admin'||t||'.example' else ' AUTH'||t||'.EXAMPLE, API'||t||'.EXAMPLE' end,case when (mask&2)>0 then 'ca-south' else 'ca-north' end,'EXTENDED',case when (mask&4)>0 then lpad((rev+1)::text,6,'0') else lpad(rev::text,6,'0') end,case when (mask&8)>0 then 'OCSP-WEST.EXAMPLE' else 'OCSP-EAST.EXAMPLE' end];
 for i in 1..6 loop
  f:='F'||i;table_rows:=array_append(table_rows,format('%s;%s;%s;%s',f,title[i],values_a[i],values_b[i]));
  different:=i in(1,4) or case i when 2 then (mask&1)>0 when 3 then (mask&2)>0 when 5 then (mask&4)>0 when 6 then (mask&8)>0 else false end;
  if different then
   diffs:=array_append(diffs,f);
   pick:=case when cardinality(diffs)<=2 then case when (first_a and cardinality(diffs)=1) or (not first_a and cardinality(diffs)=2) then 'A' else 'B' end when get_byte(h,6+i)%2=0 then 'A' else 'B' end;
   other:=case pick when 'A' then 'B' else 'A' end;edits:=array_append(edits,f||'='||pick);
   auth_rows:=array_append(auth_rows,format('%s;%s;%s;PROD;OK',f,pick,rev));
   auth_rows:=array_append(auth_rows,case (i+get_byte(h,5))%3 when 0 then format('%s;%s;%s;PROD;OK',f,other,rev-1) when 1 then format('%s;%s;%s;LAB;OK',f,other,rev) else format('%s;%s;%s;PROD;BRAK',f,other,rev) end);
  end if;
 end loop;
 select string_agg(row_data,chr(10) order by md5(seed||row_data)) into receipt from unnest(auth_rows) q(row_data);
 measured:=case when turn=1 then expected||'X' else expected end;
 answer:=case turn when 0 then 'SCAL|'||expected when 1 then 'KWARANTANNA|ODCISK' else 'KWARANTANNA|SWIADEK' end;
 return jsonb_build_object('title','CR-012 · Sprzeczne wersje','level',8,'category','Cryptography','brief','Dwa odpisy certyfikatu zawierają sprzeczne decyzje. Odróżnij zmiany merytoryczne od kosmetycznych i zbuduj uzgodniony rekord z obu kopii.',
 'files',jsonb_build_object('01-cr012-reguly.txt',format('Rewizja bieżąca: %s. Nazwy i profile porównuj bez wielkości liter; w SAN liczy się zestaw nazw bez odstępów i kolejności; numer seryjny to liczba dziesiętna. W etapie uzgodnienia nie wpisuj pól równoważnych. Dla każdej rzeczywistej rozbieżności kopiuj wyłącznie wartość wskazaną przez poświadczenie z bieżącej rewizji, zakresu PROD i pieczęci OK. Do scalania wymagane są jednocześnie zgodny odcisk i niezależny świadek; jeśli oba zawiodą, pierwszeństwo ma ODCISK.',rev),
 '02-cr012-wersje.csv','ID;POLE;WERSJA_A;WERSJA_B'||chr(10)||array_to_string(table_rows,chr(10)),
 '03-cr012-zrodla.csv','ID;KOPIA;REWIZJA;ZAKRES;PIECZEC'||chr(10)||receipt,
 '04-cr012-odbior.txt',format('Odcisk oczekiwany: %s. Odcisk zmierzony: %s. Niezależny świadek: %s.',expected,measured,case when turn=2 then 'BRAK' else 'OK' end)),
 'prompts',array['Zaznacz wyłącznie rzeczywiste rozbieżności. Podaj rosnące ID połączone +.','Uzgodnij każdą rozbieżność. Podaj ID=A lub ID=B, po przecinku w kolejności rosnącej po ID.','Podaj SCAL|ODCISK albo KWARANTANNA|ODCISK / KWARANTANNA|SWIADEK.'],
 'hints',array['Najpierw odróżnij treść od reprezentacji.','Kolejność SAN i zera na początku numeru nie zmieniają znaczenia.','Sprawdź jednocześnie rewizję, zakres i ważność poświadczenia.','Do scalania nie wystarczy sam zgodny odcisk.'],
 'answers',array[array_to_string(diffs,'+'),array_to_string(edits,','),answer],
 'review',format('Rozbieżności: %s. Uzgodnione źródła: %s. Po niezależnym odbiorze wynik to %s.',array_to_string(diffs,' + '),array_to_string(edits,', '),answer));
end $f$;
revoke all on function agc_ctf_private.crypto_cr012(text) from public,anon,authenticated;

create function agc_ctf_private.crypto_cr013(seed text) returns jsonb language plpgsql immutable strict set search_path='' as $f$
declare h bytea:=sha256(convert_to(seed||':triage-cr013','UTF8')); ids text[]; base int:=200+get_byte(h,0); skew boolean:=get_byte(h,1)%2=0; settled boolean:=get_byte(h,2)%2=0; alerts text; owners text; classification text; queue text[]; last_action text;
begin
 select array_agg('A'||(10+i) order by md5(seed||':alert:'||i)) into ids from generate_series(1,6)i;
 select string_agg(row_data,chr(10) order by row_data collate "C") into alerts from unnest(array[
 format('%s;PROD;MIGRACJA;ARCH-1;%s',ids[1],base+1),format('%s;PROD;MIGRACJA;ARCH-1;%s',ids[2],base+4),
 format('%s;LAB;MIGRACJA;ARCH-1;%s',ids[3],base+1),format('%s;PROD;USZKODZENIE;ARCH-2;%s',ids[4],base+2),
 format('%s;PROD;MIGRACJA;ARCH-2;%s',ids[5],base+1),format('%s;LAB;USZKODZENIE;ARCH-2;%s',ids[6],base+2)]) q(row_data);
 select string_agg(row_data,chr(10) order by row_data collate "C") into owners from unnest(array[
 format('%s;ZESPOL-A;2;%s',ids[2],base+11),format('%s;ZESPOL-B;3;%s',ids[4],base+case when skew then 7 else 9 end),
 format('%s;ZESPOL-C;3;%s',ids[5],base+case when skew then 9 else 7 end)]) q(row_data);
 queue:=case when skew then array[ids[4],ids[5],ids[2]] else array[ids[5],ids[4],ids[2]] end;
 select string_agg(x.id||'='||x.status,',' order by x.id collate "C") into classification from unnest(ids,array['WYCISZ','ESKALUJ','OBSERWUJ','ESKALUJ','ESKALUJ','OBSERWUJ']) x(id,status);
 last_action:=case when settled then 'PRZEKAZ|'||queue[2] else 'PRZEKAZ|'||queue[1] end;
 return jsonb_build_object('title','CR-013 · Fałszywy alarm','level',8,'category','Cryptography','brief','Dyżur archiwum certyfikatów. Odseparuj zatwierdzone zdarzenia serwisowe i ruch LAB, uporządkuj eskalacje według SLA i skoryguj kolejkę po niezależnej kontroli.',
 'files',jsonb_build_object('01-triage-mandat.txt',format('WYCISZ tylko dokładny wyjątek serwisowy: PROD + MIGRACJA + ARCH-1, okno [%s,%s) w minutach. Każdy alert LAB oznacz OBSERWUJ. Pozostałe PROD oznacz ESKALUJ. Do przekazania sortuj zgłoszenia najpierw malejąco po wadze, następnie rosnąco po minucie SLA. Po niezależnej kontroli przekaż pierwszy nierozstrzygnięty alert. Zweryfikowany fałszywy alarm zdejmij, ale bez dowodu nie zmieniaj kolejki.',base,base+4),
 '02-triage.csv','ID;ZAKRES;TYP;KOLEKTOR;MINUTA'||chr(10)||alerts,
 '03-triage-wlasciciele.csv','ID;WLASCICIEL;WAGA;MINUTA_SLA'||chr(10)||owners,
 '04-triage-decyzja.txt',format('Niezależna kontrola pierwszego zgłoszenia %s: %s. Pozostałych zgłoszeń nie zamykano.',queue[1],case when settled then 'audyt potwierdził zaplanowany test sondy oraz prawidłowy zapis źródłowy, więc można go zdjąć' else 'nie ma dowodu, że alert jest fałszywy; pozostaw go w kolejce' end)),
 'prompts',array['Przypisz WYCISZ, OBSERWUJ lub ESKALUJ wszystkim alertom. Podaj ID=AKCJA po przecinku, rosnąco po ID.','Ułóż kolejkę trzech eskalacji. Podaj ID oddzielone znakiem >.','Po niezależnej kontroli podaj PRZEKAZ|ID pierwszej nierozstrzygniętej eskalacji.'],
 'hints',array['Wyjątek wymaga dopasowania wszystkich pól naraz.','Prawa granica okna jest wyłączona; LAB nie trafia do kolejki.','Gdy dwie wagi są równe, wcześniejsze SLA wygrywa.','Tylko niezależne potwierdzenie pozwala zdjąć pierwszy alert.'],
 'answers',array[classification,array_to_string(queue,'>'),last_action],
 'review',format('Wyjątek dotyczy tylko %s; LAB zostaje pod obserwacją. Kolejka z tabeli SLA: %s. Po niezależnej kontroli dyspozycja to %s.',ids[1],array_to_string(queue,'>'),last_action));
end $f$;
revoke all on function agc_ctf_private.crypto_cr013(text) from public,anon,authenticated;

create function agc_ctf_private.crypto_cr014(seed text) returns jsonb language plpgsql immutable strict set search_path='' as $case$
declare h bytea:=sha256(convert_to(seed||':archive-canary','UTF8')); routes text[]; shift int:=14+get_byte(h,0)%19; n1 int:=420+get_byte(h,1); n2 int:=340+get_byte(h,2); n3 int:=270+get_byte(h,3); cap int; trial int:=get_byte(h,4)%3; queue_limit int:=8+get_byte(h,5)%9; queues int; receipt text; cut_rows text; read_rows text; outcome text;
begin
 select array_agg('R'||(50+n) order by md5(seed||':route:'||n)) into routes from generate_series(1,5)n;
 cap:=((shift+2)*n1)/100+((shift+2)*n2)/100+((shift+2)*n3)/100;
 select string_agg(line,chr(10) order by line collate "C") into cut_rows from unnest(array[
  routes[1]||';POLNOC;PROD;OK;OK',routes[2]||';WSCHOD;PROD;OK;OK',routes[3]||';WSCHOD;LAB;OK;OK',routes[4]||';ZACHOD;PROD;BLAD;OK',routes[5]||';WSCHOD;PROD;OK;BRAK']) a(line);
 read_rows:=format(E'DZIAL;ODCZYTY;MINIMUM\nDOSTEP;%s;%s\nPODPIS;%s;%s\nKONTROLA;%s;%s',n1,(shift*n1)/100,n2,(shift*n2)/100,n3,(shift*n3)/100);
 receipt:=case when trial=1 then 'BRAK' else 'OK' end;
 queues:=case when trial=2 then queue_limit+1 else queue_limit end;
 outcome:=case trial when 0 then 'UTRZYMAJ|'||routes[1] when 1 then 'COFNIJ|DZIENNIK' else 'COFNIJ|KOLEJKA' end;
 return jsonb_build_object('title','CR-014 · Próba odbiorowa','level',8,'category','Cryptography','brief','Uruchom próbne przełączenie odczytów archiwum certyfikatów na niezależną replikę. Wyznacz najmniejszy bezpieczny ruch i rozstrzygnij, czy można utrzymać przełączenie.',
 'files',jsonb_build_object('01-odbior-mandat.txt','Działająca replika: WSCHOD. Nowy tor musi być niezależny od WSCHOD, obsługiwać PROD oraz potwierdzać zgodność odczytu i ciągłość dziennika. Próba korzysta z jednakowego całkowitego procentu ruchu w każdym dziale, od 0 do 100. Dla każdej grupy zaokrąglij liczbę odczytów w dół przed ich zsumowaniem. Dobierz najmniejszy procent, który spełnia każde minimum i nie przekracza pojemności. Do utrzymania pilotażu wymagaj poprawnego odczytu, podpisanego potwierdzenia dziennika oraz kolejki nie większej niż limit. Brak potwierdzenia dziennika ma pierwszeństwo przed kolejką.',
 '02-odbior-repliki.csv','ID;DOMENA;ZAKRES;ODCZYT;DZIENNIK'||chr(10)||cut_rows,
 '03-odbior-ruch.csv','POJEMNOSC;'||cap||chr(10)||read_rows,
 '04-odbior-proba.txt',format('Po próbnym przełączeniu na %s: zgodność odczytu OK; podpisane potwierdzenie dziennika: %s; kolejka: %s; limit kolejki: %s. Utrzymanie pilotażu nie oznacza pełnej migracji.',routes[1],receipt,queues,queue_limit)),
 'prompts',array['Wybierz ID niezależnej repliki spełniającej trzy warunki odbioru.','Podaj ID_REPLIKI|PROCENT dla najmniejszego bezpiecznego udziału ruchu.','Podaj UTRZYMAJ|ID_REPLIKI, COFNIJ|DZIENNIK albo COFNIJ|KOLEJKA.'],
 'hints',array['Najpierw odrzuć replikę współdzielącą domenę awarii.','Sprawdź jednocześnie zakres, zgodność odczytu i dziennik.','Zaokrąglij osobno dla każdego działu i testuj najmniejszą nastawę.','Potwierdzenie dziennika jest obowiązkowe nawet wtedy, gdy kolejka nie przekracza limitu.'],
 'answers',array[routes[1],routes[1]||'|'||shift,outcome],'review',format('Replika %s jest niezależna i spełnia warunki. Najmniejszy udział to %s%%. Końcowy werdykt: %s.',routes[1],shift,outcome));
end $case$;
revoke all on function agc_ctf_private.crypto_cr014(text) from public,anon,authenticated;

alter function agc_ctf_private.crypto_manifest(integer,text) rename to crypto_manifest_first_eleven;
create function agc_ctf_private.crypto_manifest(m integer,seed text) returns jsonb
language plpgsql immutable strict set search_path='' as $case$
begin
 if m between 1 and 11 then return agc_ctf_private.crypto_manifest_first_eleven(m,seed);end if;
 case m
 when 12 then return agc_ctf_private.crypto_cr012(seed);
 when 13 then return agc_ctf_private.crypto_cr013(seed);
 when 14 then return agc_ctf_private.crypto_cr014(seed);
 else raise exception 'Brak misji';
 end case;
end $case$;
revoke all on function agc_ctf_private.crypto_manifest(integer,text) from public,anon,authenticated;

create or replace function agc_ctf_private.crypto_batch_files(m integer,stage integer,files jsonb) returns jsonb
language sql immutable strict set search_path='' as $fn$
 select case when stage=1 then files - later - last when stage=2 then files - last else files end
 from (select
  (array['03-budzet-telemetria.txt','02-slepa-proba.csv','03-certyfikat-indeks.csv','03-cr012-zrodla.csv','03-triage-wlasciciele.csv','03-odbior-ruch.csv'])[m-8] as later,
  (array['04-budzet-decyzja.txt','03-odsloniecie.txt','04-certyfikat-odbior.txt','04-cr012-odbior.txt','04-triage-decyzja.txt','04-odbior-proba.txt'])[m-8] as last) paths;
$fn$;

alter table agc_ctf_private.bin_progress drop constraint bin_progress_mission_check,add check(mission between 1 and 17);
do $migration$
declare d text;
begin
 d:=pg_get_functiondef('agc_ctf_private.genesis_single_cases()'::regprocedure);
 if strpos(d,'generate_series(1,11)i')=0 then raise exception 'Unexpected single catalog';end if;
 execute replace(d,'generate_series(1,11)i','generate_series(1,14)i');
 d:=pg_get_functiondef('public.genesis_crypto_stage(int,int,text,boolean)'::regprocedure);
 if strpos(d,'not between 4 and 14')=0 or strpos(d,'p_mission between 12 and 14')=0 then raise exception 'Unexpected single grading';end if;
 execute replace(replace(d,'not between 4 and 14','not between 4 and 17'),'p_mission between 12 and 14','p_mission between 12 and 17');
 d:=pg_get_functiondef('arena2035.catalog()'::regprocedure);
 if strpos(d,$old$Brakujący fragment","category":"Cryptography","difficulty":8}]'::jsonb$old$)=0 then raise exception 'Unexpected arena catalog';end if;
 execute replace(d,$old$Brakujący fragment","category":"Cryptography","difficulty":8}]'::jsonb$old$,
  $new$Brakujący fragment","category":"Cryptography","difficulty":8},{"id":1012,"title":"CR-012 · Sprzeczne wersje","category":"Cryptography","difficulty":8},{"id":1013,"title":"CR-013 · Fałszywy alarm","category":"Cryptography","difficulty":8},{"id":1014,"title":"CR-014 · Próba odbiorowa","category":"Cryptography","difficulty":8}]'::jsonb$new$);
 d:=pg_get_functiondef('arena2035.case_data(integer,uuid)'::regprocedure);
 if strpos(d,'between 1001 and 1011')=0 then raise exception 'Unexpected arena case bounds';end if;
 execute replace(d,'between 1001 and 1011','between 1001 and 1014');
 d:=pg_get_functiondef('public.agc_arena_match(text,jsonb)'::regprocedure);
 if strpos(d,'between 1001 and 1011')=0 or strpos(d,'m between 1003 and 1011')=0 or strpos(d,'m between 1009 and 1011')=0 then raise exception 'Unexpected multiplayer grading';end if;
 execute replace(replace(replace(d,'between 1001 and 1011','between 1001 and 1014'),'m between 1003 and 1011','m between 1003 and 1014'),'m between 1009 and 1011','m between 1009 and 1014');
end $migration$;

-- Freeze official scoring rules when a new event is created; existing events are untouched.
create index if not exists agc_arena_official_wrong_idx on arena2035.log(event,team,mission) where kind='wrong';
create function arena2035.official_attempts(p_event uuid,p_team uuid,p_mission int) returns integer
language sql stable set search_path='' as $f$
 select greatest(0,3-count(*)::int) from arena2035.log
 where event=p_event and team=p_team and mission=p_mission and kind='wrong';
$f$;
revoke all on function arena2035.official_attempts(uuid,uuid,int) from public,anon,authenticated;

do $migration$
declare d text:=pg_get_functiondef('public.agc_arena_match(text,jsonb)'::regprocedure);
begin
 if strpos(d,'next_stage int;')=0 or strpos(d,$old$'missionMode','independent');$old$)=0
  or strpos(d,$old$'mission',m_id,'started'$old$)=0 or strpos(d,$old$if action='open' then return jsonb_build_object('integrity'$old$)=0
  or strpos(d,$old$if body is null or body<>(case when action='flag' then flag else pack->'answers'->>(st-1) end) then$old$)=0
  then raise exception 'Unexpected Arena attempt contract';end if;
 d:=replace(d,'next_stage int;','next_stage int; official_remaining integer;');
 d:=replace(d,$old$'missionMode','independent');$old$,$new$'missionMode','independent','official',coalesce(data->'config'->>'official','false')='true' or coalesce(data->'config'->>'mode','')='EXAM ARENA');$new$);
 d:=replace(d,$old$'mission',m_id,'started'$old$,$new$'mission',m_id,'attemptsRemaining',case when ev.config->>'official'='true' then arena2035.official_attempts(ev.id,person.team,m_id) end,'started'$new$);
 d:=replace(d,$old$if action='open' then return jsonb_build_object('integrity'$old$,$new$
 if ev.config->>'official'='true' then
  official_remaining:=arena2035.official_attempts(ev.id,person.team,m);
  if official_remaining=0 then
   return jsonb_build_object('accepted',false,'burned',true,'attemptsRemaining',0,'next',next_stage);
  end if;
 end if;
 if action='open' then return jsonb_build_object('attemptsRemaining',official_remaining,'integrity'$new$);
 d:=replace(d,$old$if body is null or body<>(case when action='flag' then flag else pack->'answers'->>(st-1) end) then$old$,$new$
 if body is null or body='' then return jsonb_build_object('accepted',false,'invalid',true,'attemptsRemaining',official_remaining);end if;
 if body<>(case when action='flag' then flag else pack->'answers'->>(st-1) end) then
 if official_remaining is not null then
  insert into arena2035.log(event,team,actor,mission,stage,kind,points,request_id,penalty_due,detail)
  values(ev.id,person.team,u,m,st,'wrong',0,req,0,case when official_remaining=1 then 'Trzeci błąd · misja spalona' else format('Błędna próba · pozostało %s',official_remaining-1) end);
  update public.agc_arena_pulse set revision=revision+1,touched=now_at where event=ev.id and touched<=now_at-interval '2 seconds';
  return jsonb_build_object('accepted',false,'burned',official_remaining=1,'attemptsRemaining',official_remaining-1,'delta',0,'due',0);
 end if;
$new$);
 d:=replace(d,$old$if body is null or body='' then$old$,$new$if official_remaining is not null and (body is null or body='') then$new$);
 d:=replace(d,$old$if body<>(case when action='flag'$old$,$new$if body is null or body<>(case when action='flag'$new$);
 execute d;
end $migration$;

-- Exam attempts are separate from practice and cannot be reset via replay.
create table agc_ctf_private.exam_progress (
 member uuid not null references auth.users(id) on delete cascade, mission int not null check(mission>0),
 step int not null default 0 check(step between 0 and 3), wrong int not null default 0 check(wrong between 0 and 3),
 primary key(member,mission)
);
create table agc_ctf_private.exam_requests (
 member uuid not null, mission int not null, request uuid not null,
 primary key(member,mission,request),
 foreign key(member,mission) references agc_ctf_private.exam_progress(member,mission) on delete cascade
);
alter table agc_ctf_private.exam_progress enable row level security;
alter table agc_ctf_private.exam_requests enable row level security;
revoke all on agc_ctf_private.exam_progress,agc_ctf_private.exam_requests from public,anon,authenticated;

create function public.genesis_single_exam(p_mission int default null,p_step int default null,p_answer text default null,p_request uuid default null)
returns jsonb language plpgsql security definer set search_path='' as $exam$
declare u uuid:=auth.uid(); p agc_ctf_private.exam_progress; seed text; c jsonb; q jsonb; files jsonb; base jsonb; answer text;
 n int; rotation int; ok boolean:=false; replayed boolean:=false; stale boolean:=false; invalid boolean:=false; mode_mission int;
begin
 perform agc_ctf_private.require_mode('single');
 if u is null then raise exception 'Brak zalogowanego gracza';end if;
 if p_mission is null then
  return coalesce((select jsonb_object_agg(mission,jsonb_build_object('step',step,'completed',step=3,'burned',wrong=3,'attemptsRemaining',3-wrong)) from agc_ctf_private.exam_progress where member=u),'{}'::jsonb);
 end if;
 if p_mission not between 1 and jsonb_array_length(agc_ctf_private.genesis_single_cases()) then raise exception 'Brak misji';end if;
 mode_mission:=p_mission-3;
 if p_mission<=3 then
  c:=agc_ctf_private.genesis_single_cases()->(p_mission-1);
 else
  select k.seed::text||':exam:'||u::text into strict seed from agc_ctf_private.integrity_variant_key k;
  c:=case when mode_mission=6 then agc_ctf_private.crypto_evidence_full(seed) else agc_ctf_private.crypto_manifest(mode_mission,seed) end;
 end if;
 insert into agc_ctf_private.exam_progress(member,mission) values(u,p_mission) on conflict do nothing;
 select * into strict p from agc_ctf_private.exam_progress where member=u and mission=p_mission for update;
 if p_step is not null then
  if p_request is null then raise exception 'Brak identyfikatora żądania';end if;
  replayed:=exists(select from agc_ctf_private.exam_requests where member=u and mission=p_mission and request=p_request);
  if not replayed and p.step<3 and p.wrong<3 then
   if p_step<>p.step then stale:=true;
   elsif coalesce(length(trim(p_answer)),0) not between 1 and 512 then invalid:=true;
   else
    answer:=upper(trim(p_answer));
    if p_mission<=3 then
     q:=c->'questions'->p.step;n:=jsonb_array_length(q)-1;
     rotation:=get_byte(sha256(convert_to(u::text||':exam:'||p_mission||':'||p.step,'UTF8')),0)%n;
     ok:=case when answer~'^[0-9]$' then answer::int<n and (answer::int+rotation)%n=(c->'answers'->>p.step)::int else false end;
    else ok:=answer=c->'answers'->>p.step;end if;
    insert into agc_ctf_private.exam_requests(member,mission,request) values(u,p_mission,p_request);
    update agc_ctf_private.exam_progress set step=step+case when ok then 1 else 0 end,wrong=wrong+case when ok then 0 else 1 end
      where member=u and mission=p_mission returning * into p;
   end if;
  end if;
 end if;
 base:=jsonb_build_object('step',p.step,'completed',p.step=3,'accepted',ok,'replayed',replayed,'stale',stale,'invalid',invalid,
  'burned',p.wrong=3,'attemptsRemaining',3-p.wrong,'operator',left(md5(u::text),8),'brief',c->>'brief');
 if p.wrong=3 then return base;end if;
 if p_mission<=3 then
  if p.step=3 then return base||jsonb_build_object('review',c->'review','result',c->'result');end if;
  q:=c->'questions'->p.step;n:=jsonb_array_length(q)-1;
  rotation:=get_byte(sha256(convert_to(u::text||':exam:'||p_mission||':'||p.step,'UTF8')),0)%n;
  return base||jsonb_build_object('question',(select jsonb_build_array(q->0)||jsonb_agg(q->(1+(j+rotation)%n) order by j) from generate_series(0,n-1)j));
 end if;
 files:=c->'files';
 if mode_mission>=9 then files:=agc_ctf_private.crypto_batch_files(mode_mission,p.step+1,files);
 elsif mode_mission=7 then
  if p.step=0 then files:=files-'03-punkty-odzysku.csv';end if;
  if p.step<2 then files:=files-'04-proba-odbiorowa.txt';end if;
 elsif mode_mission=8 then
  if p.step=0 then files:=files-'04-rejestr-osob.csv';end if;
  if p.step<2 then files:=files-'05-raport.txt';end if;
 end if;
 return base||jsonb_build_object('files',files,'prompts',c->'prompts',
  'solvedPacks',case when mode_mission=6 and p.step>=2 then jsonb_build_array(c->'answers'->>0,c->'answers'->>1) when mode_mission=6 and p.step=1 then jsonb_build_array(c->'answers'->>0) end,
  'review',case when p.step=3 then c->'review' end);
end $exam$;
revoke all on function public.genesis_single_exam(integer,integer,text,uuid) from public,anon;
grant execute on function public.genesis_single_exam(integer,integer,text,uuid) to authenticated;
