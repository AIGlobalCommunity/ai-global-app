create function agc_ctf_private.priority_context_review_case(m integer, secret text) returns jsonb
language plpgsql immutable strict set search_path='' as $$
declare
 h bytea:=sha256(convert_to(secret||':decision:'||m,'UTF8'));tag text:=upper(substr(encode(h,'hex'),1,5));
 f jsonb;s jsonb;t jsonb;ans text[];review text;
 a text;b text;c text;item text;topic text;selected text;ref text;label text;choice text;
 i int;j int;k int;n int;v int;clock int:=20+get_byte(h,0)%20;rot int:=get_byte(h,1)%6;slot int:=1+get_byte(h,2)%3;
 gain int;best int:=-1;cost int;bestcost int;deadline int;bad int:=0;tot int:=0;ix int;obs int;expected int;ids text[]:='{}';
 prices int[]:='{}';gains int[]:='{}';times int[]:='{}';names text[]:='{}';
begin
 if m=71 then
  a:='request,decision,loss_if_wrong,loss_if_informed,delivery,decision_at';b:='decision,owner,status';
  for i in 1..6 loop
   k:=(i+rot)%6;item:=format('P-%s-%s',tag,i);topic:='D-'||tag||'-'||i;
   v:=case k when 0 then 75+get_byte(h,14)%20 when 1 then 100 when 2 then 99 else 40+i end;deadline:=clock+10+i;
   a:=a||chr(10)||concat_ws(',',item,topic,v+10,10,case when k=1 then deadline+1 else deadline-1 end,deadline);
   b:=b||chr(10)||concat_ws(',',topic,'DESK-'||i,case when k=2 then 'CLOSED' else 'OPEN' end);
   if k=0 then selected:=item;end if;
  end loop;
  f:=jsonb_build_object('/evidence/queue.csv',a,'/evidence/owners.csv',b,'/evidence/mandate.txt','Dyżur ma jedno okno na przygotowanie informacji. Wybierz otwartą decyzję, której informacja dotrze najpóźniej w chwili decyzji i najbardziej zmniejszy stratę (loss_if_wrong minus loss_if_informed). Raport REQUEST|UNIKNIĘTA_STRATA.');
  a:='source,question,domain,cost,minutes,verified';deadline:=10+get_byte(h,4)%5;
  for i in 1..6 loop
   item:='SRC-'||tag||'-'||i;
   prices[i]:=2+get_byte(h,i)%8;times[i]:=case when i<=3 then deadline-i else deadline-2+get_byte(h,6+i)%6 end;
   names[i]:=item;
   a:=a||chr(10)||concat_ws(',',item,selected,case when i%2=0 then 'FIELD' else 'ARCHIVE' end,prices[i],times[i],case when i=5 then 'NO' else 'YES' end);
  end loop;
  for i in 1..5 loop for j in i+1..6 loop
   if i<>5 and j<>5 and i%2<>j%2 and greatest(times[i],times[j])<=deadline then
    cost:=prices[i]+prices[j];if bestcost is null or cost<bestcost then bestcost:=cost;ids:=array[names[i],names[j]];end if;
   end if;
  end loop;end loop;
  s:=jsonb_build_object('/evidence/collection.csv',a,'/evidence/tasking.txt',format('Zdobądź po jednym zweryfikowanym źródle FIELD i ARCHIVE dla wybranego pytania. Źródła działają równolegle. Limit %s min. Minimalizuj koszt, przy remisie wybierz pierwszą alfabetycznie parę posortowanych ID. Raport ID|ID|KOSZT.',deadline));
  n:=get_byte(h,10)%2;v:=get_byte(h,11)%2;
  t:=jsonb_build_object('/evidence/returns.csv','source,signal,signature'||chr(10)||concat_ws(',',ids[1],'AMBER','VALID')||chr(10)||concat_ws(',',ids[2],case when n=1 then 'AMBER' else 'BLUE' end,case when v=1 then 'VALID' else 'DRAFT' end)||chr(10)||concat_ws(',','OTHER','AMBER','VALID'),
  '/evidence/decision.txt','Do zamknięcia wymagane są dwie zgodne odpowiedzi VALID z przydzielonych źródeł. Raport REQUEST|LICZBA_WAŻNYCH|BRIEF albo KEEP_OPEN.');
  ans:=array[concat_ws('|',selected,75+get_byte(h,14)%20),concat_ws('|',ids[1],ids[2],bestcost),concat_ws('|',selected,1+v,case when n=1 and v=1 then 'BRIEF' else 'KEEP_OPEN' end)];
  review:='Wartość informacji zależy od decyzji i momentu dostarczenia. Dwa meldunki pozwalają zamknąć potrzebę dopiero po uzgodnieniu treści oraz pochodzenia.';
 elsif m=72 then
  a:='event,site,minute,signal';b:='window,site,start_min,end_min,expected,approved';
  b:=b||chr(10)||concat_ws(',','W1','NORTH',clock,clock+10,'GAP','YES')||chr(10)||concat_ws(',','W2','SOUTH',clock+10,clock+20,'RESET','YES')||chr(10)||concat_ws(',','W3','WEST',clock,clock+30,'GAP','NO');
  for i in 1..9 loop
   k:=(i+rot)%9;item:='OBS-'||tag||'-'||i;
   a:=a||chr(10)||concat_ws(',',item,case when k in (0,1,2,6) then 'NORTH' when k in (3,4,7) then 'SOUTH' else 'WEST' end,clock+(array[0,5,9,10,19,12,10,15,4])[k+1],case when k in (3,4) then 'RESET' else 'GAP' end);
   if k>=5 then ids:=array_append(ids,item);end if;
  end loop;
  f:=jsonb_build_object('/evidence/signals.csv',a,'/evidence/service-windows.csv',b,'/evidence/calendar.txt','Zestaw alarmy z zatwierdzonymi pracami terenowymi. Wyjaśnienie musi pasować do site, sygnału i czasu: start włącznie, end wyłącznie. Podaj rosnąco ID wszystkich alarmów pozostających bez wyjaśnienia, oddzielone |.');
  a:='event,sensor,observation,receipt';b:='sensor,family';n:=slot;
  for i in 1..4 loop for j in 1..3 loop
   ref:=format('S-%s-%s',i,j);
   b:=b||chr(10)||concat_ws(',',ref,case when i=n or j=3 then 'F'||j else 'F1' end);
   a:=a||chr(10)||concat_ws(',',ids[i],ref,case when j=3 then 'TEST' else 'UNSCHEDULED_CHANGE' end,case when i=4 and j=2 then 'DRAFT' else 'VALID' end);
  end loop;end loop;
  s:=jsonb_build_object('/evidence/witnesses.csv',a,'/evidence/families.csv',b,'/evidence/escalation.txt','Eskalacja wymaga UNSCHEDULED_CHANGE, podpisów VALID i dwóch niezależnych rodzin telemetrycznych dla tego samego alarmu. Podaj EVENT|LICZBA_NIEZALEŻNYCH_RODZIN. Dwa sensory mogą współdzielić źródło.');
  v:=get_byte(h,9)%2;
  t:=jsonb_build_object('/evidence/field-note.csv','event,change,authority,signature'||chr(10)||concat_ws(',',ids[n],'EMERGENCY_SERVICE','FIELD_LEAD',case when v=1 then 'VALID' else 'PENDING' end)||chr(10)||concat_ws(',',ids[n],'EXERCISE','OBSERVER','VALID'),
  '/evidence/handover.txt','Dyżurny otrzymał spóźniony protokół terenowy. Uznaj fizyczną przyczynę zdarzenia tylko dla FIELD_LEAD, EMERGENCY_SERVICE i VALID. Raport EVENT|FIELD_SERVICE albo UNRESOLVED|AMEND albo CONTINUE. Bez potwierdzenia nie przypisuj sprawcy.');
  ans:=array[array_to_string(ids,'|'),ids[n]||'|2',concat_ws('|',ids[n],case when v=1 then 'FIELD_SERVICE' else 'UNRESOLVED' end,case when v=1 then 'AMEND' else 'CONTINUE' end)];
  review:='Brak dopasowania do kalendarza uzasadnia dochodzenie. Potwierdzenie zmiany nie przesądza o sprawcy. Meldunek należy aktualizować po sprawdzeniu autorytetu i podpisu.';
 elsif m=73 then
  -- Safe review of generated accounting code using integer amounts and archived traces.
  k:=get_byte(h,4)%2;v:=10+2*(get_byte(h,3)%15);
  a:='delivery,business_id,amount';b:='delivery,posted';bad:=0;
  for i in 1..5 loop
   item:='DEL-'||tag||'-'||i;ix:=case when i in (3,5) then i-2 else i end;
   n:=case when i in (1,3,5) then v+1 else v+2 end;
   if i=5 then ix:=1;end if;
   expected:=case when i in (3,5) then 0 else (n+1)/2 end;
   obs:=case when k=0 then (n+1)/2 else case when i in (3,5) then 0 else n/2 end end;
   a:=a||chr(10)||concat_ws(',',item,'B-'||tag||'-'||ix,n);b:=b||chr(10)||concat_ws(',',item,obs);
   if obs<>expected then bad:=bad+1;end if;
  end loop;
  f:=jsonb_build_object('/evidence/deliveries.csv',a,'/evidence/journal.csv',b,
  '/evidence/contract.txt','Przegląd wygenerowanego modułu księgowania. Dla pierwszej dostawy business_id zaksięguj połowę amount, połówkę jednostki zaokrąglając w górę. Ponowienia tej samej operacji wnoszą zero. Kolejność pliku deliveries jest kolejnością dostaw. Porównaj dziennik z kontraktem. Raport REPLAY_KEY albo ROUNDING|LICZBA_NIEZGODNYCH_DOSTAW.',
  '/evidence/source.txt',case when k=0 then 'for delivery in stream: if unseen(delivery.id): post((amount+1) div 2); remember(delivery.id)' else 'for delivery in stream: if unseen(business_id): post(amount div 2); remember(business_id)' end);
  a:='test,amount,deliveries,unique_business_ids,fixture_cost';
  for i in 1..5 loop
   j:=(i+rot)%5;item:='REG-'||tag||'-'||i;
   a:=a||chr(10)||concat_ws(',',item,case when j in (0,2) then v+1 else v end,case when j in (1,2,4) then 2 else 1 end,case when j=4 then 2 else 1 end,case when j=2 then 8 else 2 end);
   if j=0 then ids[1]:=item;elsif j=1 then ids[2]:=item;end if;
  end loop;
  s:=jsonb_build_object('/evidence/tests.csv',a,'/evidence/regression.txt','Przygotuj dwa testy izolujące błędy: pierwszy tylko zaokrąglenie (jedna nieparzysta dostawa), drugi tylko ponowienie (parzysta kwota, dwie dostawy jednego business_id). Każda dostawa w danym teście ma podaną kwotę. Raport TEST_ZAOKR|TEST_PONOWIENIA|ŁĄCZNY_KOSZT.');
  cost:=v/2;v:=get_byte(h,7)%2;n:=get_byte(h,8)%2;
  c:='test,expected,actual,receipt'||chr(10)||concat_ws(',',ids[1],cost+1,cost+1,'SIGNED')||chr(10)||concat_ws(',',ids[2],cost,cost+v,case when n=1 then 'SIGNED' else 'DRAFT' end)||chr(10)||'HISTORIC,100,100,SIGNED';
  t:=jsonb_build_object('/evidence/candidate.csv',c,'/evidence/release.txt','Odbiór poprawki wymaga zgodności actual=expected i SIGNED dla obu wybranych testów. Ignoruj archiwalny test. Raport LICZBA_ZALICZONYCH|MERGE albo RETURN.');
  ans:=array[concat_ws('|',case when k=0 then 'REPLAY_KEY' else 'ROUNDING' end,bad),concat_ws('|',ids[1],ids[2],4),case when n=1 and v=0 then '2|MERGE' else '1|RETURN' end];
  review:='Oddziel zgodność arytmetyczną od jednokrotnego księgowania. Dwa niezależne testy pozwalają wskazać, która gwarancja została naruszona.';
 else raise exception 'Unsupported decision lab';end if;
 return jsonb_build_object('files',f,'stage2',s,'stage3',t,'answers',ans,'review',review||' Raporty: '||array_to_string(ans,' → '));
end $$;
revoke all on function agc_ctf_private.priority_context_review_case(integer,text) from public,anon,authenticated;
do $migration$
declare patch record;target regprocedure;def text;
begin
 for patch in select * from(values
 ('console_case','if m between 68 and 70 then','if m between 71 and 73 then return agc_ctf_private.priority_context_review_case(m,secret);end if; if m between 68 and 70 then'),
 ('shadow_case','m between 44 and 70','m between 44 and 73'),
 ('agc_ctf','between 13 and 70','between 13 and 73'),('agc_ctf','between 26 and 70','between 26 and 73'),
 ('agc_ctf_help','between 26 and 70','between 26 and 73'),
 ('agc_ctf_help','case p_mission when 68',$h$case p_mission when 71 then (array['Sprawdź właściciela i stan decyzji.','Porównuj unikniętą stratę po odrzuceniu spóźnionych odpowiedzi.','Para źródeł działa równolegle.','Dwie ważne odpowiedzi muszą być także zgodne.'])[lvl] when 72 then (array['Sprawdź koniec okna i zgodę na prace.','Porównaj również oczekiwany sygnał.','Dwa sensory nie muszą oznaczać dwóch niezależnych rodzin.','W protokole sprawdź jednocześnie rolę i ważność podpisu.'])[lvl] when 73 then (array['Rozróżnij dostawę i operację biznesową.','Odtwórz pierwszy wiersz niezgodny z kontraktem.','Izoluj nieparzystą kwotę i powtórzenie jako osobne przypadki.','Porównaj pokwitowania tylko dla dwóch testów z Twojej macierzy.'])[lvl] when 68$h$),
 ('agc_ctf_operation_stage','between 13 and 70','between 13 and 73'),('agc_ctf_operation_stage','68,69,70 then','68,69,70,71,72,73 then'),('agc_ctf_operation_stage','between 44 and 70','between 44 and 73'),
 ('agc_ctf_stage_catalog','between 2 and 70','between 2 and 73'),('agc_ctf_foundation_report','between 1 and 70','between 1 and 73'),('record_assessment_stage','between 1 and 70','between 1 and 73')
 )v(fn,old,new) loop
 select oid::regprocedure into strict target from pg_proc where pronamespace='agc_ctf_private'::regnamespace and proname=patch.fn;
 def:=pg_get_functiondef(target);if strpos(def,patch.old)=0 then raise exception 'Unexpected implementation %: %',target,patch.old;end if;execute replace(def,patch.old,patch.new);
 end loop;
end $migration$;
insert into agc_ctf_private.operation_catalog(mission,title,difficulty,ready) values (71,'Decision Window',8,true),(72,'Field Context',8,true),(73,'Ledger Replay',8,true);
insert into agc_ctf_private.nice_statement_220 values ('K1195','Knowledge of priority information requirements'),('S0528','Skill in identifying priority information'),('T1647','Develop priority information requirements'),('K1009','Knowledge of threat intelligence principles and practices'),('S0900','Skill in analyzing information from multiple sources'),('T1770','Report on adversarial activities that fulfill priority information requirements'),('K1319','Knowledge of code review processes'),('S0972','Skill in performing code reviews'),('T1590','Identify programming flaws') on conflict do nothing;
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (71,1,'nice','K1195','priority-window-1',1,10,8),(71,2,'nice','S0528','priority-window-2',1,10,8),(71,3,'nice','T1647','priority-window-3',1,10,8),(71,3,'ecsf','tasks:Translate business requirements into Intelligence Requirements','priority-window-3',1,10,8),(72,1,'nice','K1009','field-context-1',1,10,8),(72,2,'nice','S0900','field-context-2',1,10,8),(72,3,'nice','T1770','field-context-3',1,10,8),(72,3,'ecsf','skills:Identify non-cyber events with implications on cyber-related activities','field-context-3',1,10,8),(73,2,'nice','K1319','ledger-review-2',1,10,8),(73,3,'nice','S0972','ledger-review-3',1,10,8),(73,1,'nice','T1590','ledger-review-1',1,10,8),(73,3,'ecsf','tasks:Develop, implement, maintain, upgrade, test cybersecurity products','ledger-review-3',1,10,8);
