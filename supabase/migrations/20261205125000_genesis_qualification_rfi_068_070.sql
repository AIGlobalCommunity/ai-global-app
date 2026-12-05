create function agc_ctf_private.qualification_rfi_case(m integer, secret text) returns jsonb
language plpgsql immutable strict set search_path='' as $$
declare
 h bytea:=sha256(convert_to(secret||':requests:'||m,'UTF8')); tag text:=upper(substr(encode(h,'hex'),1,5));
 f jsonb;s jsonb;t jsonb;ans text[];review text;
 a text;b text;c text;item text;winner text;trace text;id text;other text;
 i int;j int;k int;n int;v int;rotation int:=get_byte(h,0)%6;slot int:=1+get_byte(h,1)%3;
 valid_ids text[]:='{}';minutes int;delta int;clock_min int;candidate int:=get_byte(h,2)%4;
 x int;y int;xx int;yy int;w int;z int;left_bit int;right_bit int;
begin
 if m=68 then
  a:='application,practice_days,assessed,age_days,sponsor';b:='application,control';
  for i in 0..5 loop
   k:=(i+rotation)%6;item:=format('APP-%s-%s',tag,i+1);
   a:=a||chr(10)||concat_ws(',',item,case when k=1 then 59 else 65+i end,case when k=2 then 'NO' else 'YES' end,case when k=3 then 181 else 90+i end,case when k=4 then 'SELF' else 'LEAD' end);
   b:=b||chr(10)||concat_ws(',',item,'BASIC')||chr(10)||concat_ws(',',item,case when k=5 then 'BASIC' else 'REVIEW' end);
   if k=0 then winner:=item;end if;
  end loop;
  f:=jsonb_build_object('/evidence/applications.csv',a,'/evidence/controls.csv',b,'/evidence/waiver.txt','Komisja rozpatruje zastąpienie modułu wstępnego praktyką. Wymogi łączne: co najmniej 60 dni, assessed YES, wiek <=180 dni, sponsor LEAD i oba różne dowody BASIC oraz REVIEW. Wskaż jedyny dopuszczalny wniosek i liczbę odrzuconych.');
  a:='route,module,requires,grants,minutes';minutes:=35+get_byte(h,4)%11;
  for i in 1..3 loop
   item:='PATH-'||tag||'-'||i;
   a:=a||chr(10)||concat_ws(',',item,'M1','BASIC','TRIAGE',15)||chr(10)||concat_ws(',',item,'M2',case when i=1+slot%3 then 'ADVANCED' else 'TRIAGE' end,'HANDOVER',case when i=slot then minutes-15 when i=1+slot%3 then 8 else minutes-5 end);
  end loop;
  s:=jsonb_build_object('/evidence/routes.csv',a,'/evidence/path.txt','Zgoda zastępuje jedynie moduł wstępny: uczestnik startuje z BASIC i REVIEW. Wybierz najszybszą wykonalną ścieżkę do HANDOVER. Moduły M1,M2 przejdź w podanej kolejności, wymagane umiejętności muszą już istnieć. Raport ROUTE|MINUTY.');
  n:=get_byte(h,5)%2;item:='PATH-'||tag||'-'||slot;
  a:='record,application,route,module,assessor,signature';for j in 1..5 loop
   a:=a||chr(10)||concat_ws(',','OBS-'||j,case when j=3 then 'ARCHIVE' else winner end,case when j=4 then 'LEGACY' else item end,case when j=1 then 'M1' else 'M2' end,case when j=5 then 'SELF' else 'INDEPENDENT' end,case when j=2 and n=0 then 'DRAFT' else 'VALID' end);
  end loop;
  t:=jsonb_build_object('/evidence/observations.csv',a,'/evidence/signoff.txt','Zamknij kwalifikację po potwierdzeniu obu modułów właściwej ścieżki tego uczestnika. Licz różne moduły tylko przy INDEPENDENT i VALID. Raport WNIOSEK|LICZBA_MODUŁÓW|QUALIFY albo EXTEND.');
  ans:=array[winner||'|5',concat_ws('|',item,minutes),concat_ws('|',winner,n+1,case when n=1 then 'QUALIFY' else 'EXTEND' end)];
  review:='Uznanie wcześniejszej praktyki uprawnia do skrótu w szkoleniu. Wydanie kwalifikacji wymaga osobnego dowodu wykonania kolejnych modułów.';
 elsif m=69 then
  delta:=2+get_byte(h,4)%6;clock_min:=120+get_byte(h,5)%40;
  winner:='SESSION-'||tag||'-'||slot;trace:='PORT-'||tag;
  f:=jsonb_build_object('/evidence/request.txt',format('Właściciel usługi pyta, która sesja użyła aliasu %s w minucie %s zegara kolektora. Synchronizacja podaje czas UTC i jednoczesny odczyt kolektora. Ustal UTC. W dzierżawach początek włączony, koniec wyłączony. Raport SESJA|MINUTA_UTC. Wniosek dotyczy sesji, nie tożsamości osoby.',trace,clock_min+delta),
  '/evidence/sync.csv','source,utc,local'||chr(10)||concat_ws(',','COLLECTOR',100,100+delta)||chr(10)||concat_ws(',','AUDIT',100,100-delta));
  a:='session,alias,start_utc,end_utc';for j in 1..6 loop
   a:=a||chr(10)||concat_ws(',','SESSION-'||tag||'-'||j,case when j<=3 then trace else 'ALT-'||tag end,clock_min+(j-slot)*10,clock_min+(j-slot+1)*10);
  end loop;f:=f||jsonb_build_object('/evidence/leases.csv',a);
  a:='ref,session,minute,source,kind,signature';n:=2+get_byte(h,6)%3;
  for j in 1..9 loop
   item:=format('EV-%s-%s',tag,lpad(j::text,2,'0'));
   a:=a||chr(10)||concat_ws(',',item,case when j=8 then 'OTHER' else winner end,case when j<=n or j>=7 then clock_min-delta+j%3 else clock_min-delta+8 end,'AUDIT',case when j=7 then 'SIM' else 'READ' end,case when j=9 then 'DRAFT' else 'VALID' end);
   if j<=n then valid_ids:=array_append(valid_ids,item);end if;
  end loop;
  s:=jsonb_build_object('/evidence/audit.csv',a,'/evidence/scope.txt','Dla ustalonej sesji uwzględnij READ z podpisem VALID w oknie UTC od ustalonej minuty do +3 min włącznie. Zegar AUDIT ma własne przesunięcie. Raport ID zdarzeń rosnąco połączone |.');
  j:=1+get_byte(h,7)%n;k:=get_byte(h,8)%2;
  t:=jsonb_build_object('/evidence/receipts.csv','ref,signature,status'||chr(10)||concat_ws(',',valid_ids[j],'VALID','RETRACT')||chr(10)||concat_ws(',',valid_ids[1+j%n],'DRAFT','RETRACT'),
  '/evidence/identity.csv','session,owner,signature'||chr(10)||concat_ws(',',winner,'OP-'||tag,case when k=1 then 'VALID' else 'MISSING' end),
  '/evidence/reply.txt','Usuń wyłącznie dowody wycofane podpisem VALID. Zarejestrowanego właściciela sesji podaj wyłącznie przy VALID w identity.csv, inaczej UNKNOWN. Raport SESJA|LICZBA_PO_KOREKCIE|WŁAŚCICIEL. Właściciel sesji nie dowodzi, kto fizycznie używał urządzenia.');
  ans:=array[concat_ws('|',winner,clock_min),array_to_string(valid_ids,'|'),concat_ws('|',winner,n-1,case when k=1 then 'OP-'||tag else 'UNKNOWN' end)];
  review:='Identyfikator sesji, wpis o właścicielu i tożsamość faktycznego użytkownika to różne twierdzenia. Odpowiedź powinna wskazać źródło oraz granice wniosku.';
 elsif m=70 then
  x:=1+get_byte(h,3)%2;y:=3+get_byte(h,4)%2;xx:=3-x;yy:=7-y;
  a:='question,cost,hours,H0,H1,H2,H3';for j in 1..6 loop
   item:='Q-'||tag||'-'||j;
   a:=a||chr(10)||concat_ws(',',item,case when j in (x,y) then 2 when j=5 then 1 else 4 end,case when j=6 then 10 else 4 end,
     0,case when j in (3,4,6) then 1 else 0 end,case when j in (1,2,6) then 1 else 0 end,case when j=5 or j=6 then 0 else 1 end);
  end loop;
  f:=jsonb_build_object('/evidence/questions.csv',a,'/evidence/commission.txt','Cztery hipotezy o przyczynie przerwy H0–H3. Każde pytanie ma odpowiedź binarną przewidywaną przez każdy model. Wybierz parę pytań o najmniejszym łącznym koszcie, która rozróżnia wszystkie cztery modele. Każde pytanie musi wrócić w 6 h; wysyłka równoległa. Raport ID rosnąco|KOSZT. Użyj pairtest dla co najmniej dwóch projektów i porównaj kolizje.');
  left_bit:=candidate/2;right_bit:=candidate%2;
  s:=jsonb_build_object('/evidence/replies.csv','question,value,scope,signature'||chr(10)||concat_ws(',','Q-'||tag||'-'||x,left_bit,'PROD','VALID')||chr(10)||concat_ws(',','Q-'||tag||'-'||y,1-right_bit,'TEST','VALID')||chr(10)||concat_ws(',','Q-'||tag||'-'||y,right_bit,'PROD','DRAFT'),
  '/evidence/gaps.txt','Zachowaj tylko odpowiedzi PROD/VALID. Podaj dwie nadal zgodne hipotezy rosnąco oraz ID pierwotnego pytania, na które nadal brakuje ważnej odpowiedzi.');
  item:='Q-'||tag||'-'||yy;n:=get_byte(h,9)%2;
  t:=jsonb_build_object('/evidence/followup.csv','question,value,scope,signature'||chr(10)||concat_ws(',',item,right_bit,'PROD',case when n=1 then 'VALID' else 'DRAFT' end)||chr(10)||concat_ws(',','Q-'||tag||'-'||xx,1-left_bit,'TEST','VALID'),
  '/evidence/final.txt','Zastępczy kanał przysłał dwa nowe meldunki. Zastosuj te same wymagania wiarygodności i macierz przewidywań. Raport LICZBA_POZOSTAŁYCH|JEDYNA_HIPOTEZA albo UNRESOLVED|CLOSE albo REQUEST.');
  ans:=array[concat_ws('|','Q-'||tag||'-'||x,'Q-'||tag||'-'||y,4),concat_ws('|','H'||(left_bit*2),'H'||(left_bit*2+1),'Q-'||tag||'-'||y),case when n=1 then '1|H'||candidate||'|CLOSE' else '2|UNRESOLVED|REQUEST' end];
  review:='Koszt pytania ma sens tylko w odniesieniu do hipotez, które rozdziela. Odpowiedź niespełniająca warunków źródłowych pozostawia lukę informacyjną.';
 else raise exception 'Unsupported qualification or RFI lab';end if;
 return jsonb_build_object('files',f,'stage2',s,'stage3',t,'answers',ans,'review',review||' Raporty: '||array_to_string(ans,' → '));
end $$;
revoke all on function agc_ctf_private.qualification_rfi_case(integer,text) from public,anon,authenticated;
do $migration$
declare patch record;target regprocedure;def text;
begin
 for patch in select * from(values
 ('console_case','if m between 65 and 67 then','if m between 68 and 70 then return agc_ctf_private.qualification_rfi_case(m,secret);end if; if m between 65 and 67 then'),
 ('shadow_case','m between 44 and 67','m between 44 and 70'),
 ('agc_ctf','between 13 and 67','between 13 and 70'),('agc_ctf','between 26 and 67','between 26 and 70'),
 ('agc_ctf_help','between 26 and 67','between 26 and 70'),
 ('agc_ctf_help','case p_mission when 65',$h$case p_mission when 68 then (array['Sprawdź kompletność zestawu dowodów.','Dwa wpisy BASIC to jedna umiejętność.','Sprawdzaj wymagania przed każdym modułem.','Licz tylko różne moduły z niezależnym podpisem.'])[lvl] when 69 then (array['Oblicz różnicę czasu osobno dla każdego urządzenia.','Koniec przedziału należy już do kolejnej dzierżawy.','Filtruj czas UTC, sesję, rodzaj i podpis jednocześnie.','Korekta DRAFT pozostawia dowód bez zmiany.'])[lvl] when 70 then (array['Sprawdź, czy dwa modele nie dają tej samej pary bitów.','Uwzględnij koszt oraz termin odpowiedzi.','Meldunki z TEST nie opisują PROD.','Bez nowej ważnej odpowiedzi mogą pozostać dwie możliwości.'])[lvl] when 65$h$),
 ('agc_ctf_operation_stage','between 13 and 67','between 13 and 70'),('agc_ctf_operation_stage','65,66,67 then','65,66,67,68,69,70 then'),('agc_ctf_operation_stage','between 44 and 67','between 44 and 70'),
 ('agc_ctf_stage_catalog','between 2 and 67','between 2 and 70'),('agc_ctf_foundation_report','between 1 and 67','between 1 and 70'),('record_assessment_stage','between 1 and 67','between 1 and 70')
 )v(fn,old,new) loop
 select oid::regprocedure into strict target from pg_proc where pronamespace='agc_ctf_private'::regnamespace and proname=patch.fn;
 def:=pg_get_functiondef(target);if strpos(def,patch.old)=0 then raise exception 'Unexpected implementation %: %',target,patch.old;end if;execute replace(def,patch.old,patch.new);
 end loop;
end $migration$;
insert into agc_ctf_private.operation_catalog(mission,title,difficulty,ready) values (68,'Qualification Gate',8,true),(69,'Lease Boundary',8,true),(70,'Question Budget',8,true);
insert into agc_ctf_private.nice_statement_220 values ('K0649','Knowledge of organizational career progressions'),('S0411','Skill in developing career paths'),('T1447','Identify training requirements'),('K1011','Knowledge of network addressing principles and practices'),('S0512','Skill in extracting metadata'),('T0569','Answer requests for information'),('K1059','Knowledge of request for information processes'),('S0375','Skill in developing information requirements'),('T0707','Generate requests for information') on conflict do nothing;
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (68,1,'nice','K0649','qualification-evidence-1',1,10,8),(68,2,'nice','S0411','qualification-evidence-2',1,10,8),(68,3,'nice','T1447','qualification-evidence-3',1,10,8),(68,3,'ecsf','tasks:Manage continuous capacity building within the organisation','qualification-evidence-3',1,10,8),(69,1,'nice','K1011','rfi-session-1',1,10,8),(69,2,'nice','S0512','rfi-session-2',1,10,8),(69,3,'nice','T0569','rfi-session-3',1,10,8),(69,3,'ecsf','tasks:Identify, recover, extract, document and analyse digital evidence','rfi-session-3',1,10,8),(70,1,'nice','K1059','rfi-design-1',1,10,8),(70,2,'nice','S0375','rfi-design-2',1,10,8),(70,3,'nice','T0707','rfi-design-3',1,10,8),(70,3,'ecsf','tasks:Translate business requirements into Intelligence Requirements','rfi-design-3',1,10,8);
