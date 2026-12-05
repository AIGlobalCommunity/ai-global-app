-- OP074–075: synthetic vulnerability management and independent control audit.
create function agc_ctf_private.patch_audit_case(m integer, secret text) returns jsonb
language plpgsql immutable strict set search_path='' as $$
declare
 h bytea:=sha256(convert_to(secret||':patch-audit:'||m,'UTF8')); tag text:=upper(substr(encode(h,'hex'),1,10));
 f jsonb;s jsonb;t jsonb;ans text[];review text;
 a text;b text;c text;d text;id text;asset text;target text;control_id text;pair_a text;pair_b text;other_a text;other_b text;
 i int;j int;k int;n int;rot int:=get_byte(h,0)%6;bias int:=get_byte(h,1)%4;
 score int;highest int:=-1;active int:=0;cost int;benefit int;best int:=-1;bestcost int;
 ids text[]:='{}'; costs int[]:='{}'; gains int[]:='{}'; valid boolean[]:='{}';
 bad int:=0;good int:=0;missing int:=0;allowerr int:=0;denyerr int:=0; excluded int:=0;
 sig text;expected text;observed text;zone text;version text;exposure text;critical int;sev int;exploit int;age int;
begin
 if m=74 then
  a:='asset,version,exposure,critical';b:='finding,asset,version,severity,exploited,age_days';
  for i in 1..6 loop
   k:=(i+rot)%6; asset:='A-'||tag||'-'||i;id:='F-'||tag||'-'||i;
   exposure:=case when k in (0,1,3) then 'PUBLIC' else 'INTERNAL' end;
   critical:=case when k in (0,2,4) then 1 else 0 end;
   sev:=case k when 0 then 8+bias%3 when 1 then 7 when 2 then 9 when 3 then 10 when 4 then 10 else 5 end;
   exploit:=case when k in (0,3,4) then 1 else 0 end;
   age:=case when k=3 then 31 else 2+i end;
   version:=case when k=4 then 'V1' else 'V2' end;
   a:=a||chr(10)||concat_ws(',',asset,'V2',exposure,critical);
   b:=b||chr(10)||concat_ws(',',id,asset,version,sev,exploit,age);
   if version='V2' and age<=30 then
    active:=active+1;score:=3*sev+case when exposure='PUBLIC' then 4 else 0 end+2*critical+5*exploit;
    if score>highest then highest:=score;target:=id;end if; if k=2 then other_a:=id;elsif k=5 then other_b:=id;end if;
   end if;
  end loop;
  f:=jsonb_build_object('/evidence/assets.csv',a,'/evidence/findings.csv',b,'/evidence/triage.txt','Rejestr assets określa aktualną wersję. Uwzględnij wyłącznie finding dla aktualnej wersji z age_days<=30. Wewnętrzny wynik priorytetu (nie CVSS): 3*severity+4 jeśli PUBLIC+2*critical+5*exploited. Raport ID_FINDING|WYNIK|LICZBA_AKTUALNYCH.');
  a:='action,finding,minutes,risk_reduction,approved';
  for i in 1..6 loop
   k:=(i+rot)%6; id:='P-'||tag||'-'||i; ids[i]:=id;
   cost:=case k when 0 then 18 when 1 then 23 when 2 then 16 when 3 then 15 when 4 then 9 else 27 end;
   benefit:=case k when 0 then 30+bias when 1 then 36 when 2 then 16+bias when 3 then 14+2*bias when 4 then 70 else 50 end;
   costs[i]:=cost;gains[i]:=benefit;valid[i]:=k<>4;
   if k in (0,1,4,5) then asset:=target;elsif k=2 then asset:=other_a;else asset:=other_b;end if;
   a:=a||chr(10)||concat_ws(',',id,asset,cost,benefit,case when valid[i] then 'YES' else 'NO' end);
  end loop;
  -- Exactly one target action (k=0,1,4,5) and one other action (k=2,3).
  for i in 1..6 loop
   for j in i+1..6 loop
    if valid[i] and valid[j] and (((i+rot)%6 in (2,3)) <> ((j+rot)%6 in (2,3))) and costs[i]+costs[j]<=40 then
     cost:=costs[i]+costs[j];benefit:=gains[i]+gains[j];
     if benefit>best or (benefit=best and cost<bestcost) then best:=benefit;bestcost:=cost;pair_a:=ids[i];pair_b:=ids[j];end if;
    end if;
   end loop;
  end loop;
  s:=jsonb_build_object('/evidence/patch-options.csv',a,'/evidence/window.txt','Wybierz dokładnie dwa zatwierdzone działania, jedno dla priorytetowego finding i jedno dla innego. Wspólne okno 40 minut, działania szeregowe. Maksymalizuj sumę risk_reduction, przy remisie minimalizuj czas, następnie wybierz leksykograficznie najmniejszą parę. Raport dwa ID rosnąco|MINUTY|REDUKCJA.');
  a:='action,signature,health,remaining_exposure,rollback_ready';
  for i in 1..6 loop
   sig:=case when ids[i]=pair_b and get_byte(h,3)%2=1 then 'DRAFT' else 'SIGNED' end;
   observed:=case when ids[i]=pair_a and get_byte(h,4)%2=1 then 'FAIL' else 'PASS' end;
   n:=case when ids[i]=pair_b and get_byte(h,5)%2=1 then 1 else 0 end;
   expected:=case when ids[i]=pair_a and get_byte(h,6)%2=1 then 'NO' else 'YES' end;
   a:=a||chr(10)||concat_ws(',',ids[i],sig,observed,n,expected);
   if ids[i] in (pair_a,pair_b) then if sig='SIGNED' and observed='PASS' and n=0 and expected='YES' then good:=good+1;else bad:=bad+1;end if;end if;
  end loop;
  t:=jsonb_build_object('/evidence/receipts.csv',a,'/evidence/acceptance.txt','Odbierz tylko dwa wybrane działania. Każde wymaga SIGNED, health=PASS, remaining_exposure=0 i rollback_ready=YES. Raport ID1|ID2|LICZBA_NIEZGODNYCH|RELEASE albo HOLD. RELEASE tylko przy 0 niezgodnych.');
  ans:=array[concat_ws('|',target,highest,active),concat_ws('|',pair_a,pair_b,bestcost,best),concat_ws('|',pair_a,pair_b,bad,case when bad=0 then 'RELEASE' else 'HOLD' end)];
  review:='Priorytet to model organizacji, nie CVSS. Wersja i aktualność ograniczają zakres. Optymalizacja okna nie zastępuje niezależnego odbioru i gotowości wycofania.';
 elsif m=75 then
  a:='scenario,control,expected,critical';b:='observation,scenario,actual,scope,signature';
  for i in 1..12 loop
   k:=(i+rot)%12;id:='Q-'||tag||'-'||lpad(i::text,2,'0');zone:=case k/4 when 0 then 'AUTH' when 1 then 'BACKUP' else 'LOG' end;
   expected:=case when k%2=0 then 'PASS' else 'BLOCK' end;
   critical:=case when k in (0,1,4,8) then 1 else 0 end;
   observed:=case when k in (1,5,8) or (k=0 and bias%2=1) then case when expected='PASS' then 'BLOCK' else 'PASS' end else expected end;
   sig:=case when k=5 then 'DRAFT' else 'SIGNED' end;
   a:=a||chr(10)||concat_ws(',',id,zone,expected,critical);
   b:=b||chr(10)||concat_ws(',','O-'||tag||'-'||lpad(i::text,2,'0'),id,observed,case when k=8 then 'TEST' else 'PROD' end,sig);
   if sig<>'SIGNED' or k=8 then excluded:=excluded+1;
   elsif expected<>observed then
    if expected='BLOCK' then allowerr:=allowerr+1;else denyerr:=denyerr+1;end if;
    if k=1 then target:=id;end if;
   end if;
  end loop;
  f:=jsonb_build_object('/evidence/scenarios.csv',a,'/evidence/observations.csv',b,'/evidence/audit-policy.txt','Każdy scenariusz wymaga dowodu PROD i SIGNED. Porównaj expected i actual. BLOCK→PASS to nieuprawnione dopuszczenie, PASS→BLOCK to błędna blokada. Wyklucz TEST i DRAFT, nie licz ich jako PASS. Raport ID_SCENARIUSZA_KRYTYCZNEGO_Z_NIEUPRAWNIONYM_DOPUSZCZENIEM|DOPUSZCZENIA|BLOKADY|WYKLUCZONE.');
  a:='sample,scenario,assessor,scope,signature,actual';
  for i in 1..8 loop
   k:=(i+rot)%8;id:='S-'||tag||'-'||i;
   if k in (0,1,2,3,4,5) then asset:=target;else asset:='OUTSIDE-'||k;end if;
   zone:=case k when 0 then 'AUD-A' when 1 then 'AUD-A' when 2 then 'AUD-B' when 3 then 'OWNER' when 4 then 'AUD-C' when 5 then 'AUD-D' else 'AUD-E' end;
   sig:=case when k=4 then 'DRAFT' else 'SIGNED' end;
   observed:=case when k=2 then 'PASS' else 'BLOCK' end;
   a:=a||chr(10)||concat_ws(',',id,asset,zone,case when k=5 then 'TEST' else 'PROD' end,sig,observed);
  end loop;
  s:=jsonb_build_object('/evidence/samples.csv',a,'/evidence/sampling.txt','Dla krytycznego scenariusza licz niezależnych asesorów AUD-* (nie OWNER) wyłącznie PROD i SIGNED. Duplikaty tego samego asesora to jeden dowód. Asesor potwierdza niezgodność, jeśli co najmniej jeden jego ważny wynik to PASS. Raport ID_SCENARIUSZA|LICZBA_ASESOROW|LICZBA_ASESOROW_Z_NIEZGODNOSCIA.');
  a:='sample,scenario,assessor,scope,signature,actual';
  for i in 1..5 loop
   k:=(i+rot)%5;id:='R-'||tag||'-'||i;
   zone:=case k when 0 then 'AUD-F' when 1 then 'AUD-G' when 2 then 'AUD-F' when 3 then 'OWNER' else 'AUD-H' end;
   sig:=case when k=4 then 'DRAFT' else 'SIGNED' end;
   observed:=case when k=1 and get_byte(h,7)%2=1 then 'PASS' else 'BLOCK' end;
   a:=a||chr(10)||concat_ws(',',id,target,zone,'PROD',sig,observed);
   if k in (0,1) and observed='BLOCK' then good:=good+1;end if;
   if k=1 and observed='PASS' then bad:=bad+1;end if;
  end loop;
  t:=jsonb_build_object('/evidence/retest.csv',a,'/evidence/closure.txt','Po poprawce wymagani są dwaj różni niezależni asesorzy PROD, SIGNED, bez żadnego ważnego wyniku PASS dla tego scenariusza. Duplikaty nie podnoszą liczby. Raport ID_SCENARIUSZA|LICZBA_ASESOROW_POTWIERDZAJACYCH_BLOCK|LICZBA_ASESOROW_Z_PASS|CLOSE albo KEEP_OPEN.');
  ans:=array[concat_ws('|',target,allowerr,denyerr,excluded),concat_ws('|',target,2,1),concat_ws('|',target,good,bad,case when good>=2 and bad=0 then 'CLOSE' else 'KEEP_OPEN' end)];
  review:='Skuteczność wymaga ważnych dowodów, a nie liczby zielonych wierszy. Duplikaty, właściciel kontroli, TEST i DRAFT nie potwierdzają niezależności.';
 else raise exception 'Unsupported patch/audit lab';end if;
 return jsonb_build_object('files',f,'stage2',s,'stage3',t,'answers',ans,'review',review||' Raporty: '||array_to_string(ans,' → '));
end $$;
revoke all on function agc_ctf_private.patch_audit_case(integer,text) from public,anon,authenticated;

do $migration$
declare patch record;target regprocedure;def text;
begin
 for patch in select * from(values
 ('console_case','if m between 71 and 73 then','if m between 74 and 75 then return agc_ctf_private.patch_audit_case(m,secret);end if; if m between 71 and 73 then'),
 ('shadow_case','m between 44 and 73','m between 44 and 75'),
 ('agc_ctf','between 13 and 73','between 13 and 75'),('agc_ctf','between 26 and 73','between 26 and 75'),
 ('agc_ctf_help','between 26 and 73','between 26 and 75'),
 ('agc_ctf_help','case p_mission when 71',$h$case p_mission when 74 then (array['Połącz finding z bieżącą wersją zasobu.','Odrzuć stare pomiary przed liczeniem priorytetu.','Sprawdź pary działań i 40 minut.','Każdy wybrany dowód wymaga czterech poprawnych pól.'])[lvl] when 75 then (array['Odrzuć TEST i DRAFT przed porównaniem.','Rozróżnij BLOCK→PASS i PASS→BLOCK.','Policz różnych niezależnych asesorów.','Po poprawce jeden ważny PASS blokuje zamknięcie.'])[lvl] when 71$h$),
 ('agc_ctf_operation_stage','between 13 and 73','between 13 and 75'),('agc_ctf_operation_stage','71,72,73 then','71,72,73,74,75 then'),('agc_ctf_operation_stage','between 44 and 73','between 44 and 75'),
 ('agc_ctf_stage_catalog','between 2 and 73','between 2 and 75'),('agc_ctf_foundation_report','between 1 and 73','between 1 and 75'),('record_assessment_stage','between 1 and 73','between 1 and 75')
 )v(fn,old,new) loop
 select oid::regprocedure into strict target from pg_proc where pronamespace='agc_ctf_private'::regnamespace and proname=patch.fn;
 def:=pg_get_functiondef(target);if strpos(def,patch.old)=0 then raise exception 'Unexpected implementation %: %',target,patch.old;end if;execute replace(def,patch.old,patch.new);
 end loop;
end $migration$;
insert into agc_ctf_private.operation_catalog(mission,title,difficulty,ready) values (74,'Patch Triage',8,false),(75,'Control Confidence',8,false);
insert into agc_ctf_private.nice_statement_220 values ('K0692','Knowledge of vulnerability assessment tools and techniques'),('S0504','Skill in identifying vulnerabilities'),('T1119','Recommend vulnerability remediation strategies'),('K1212','Knowledge of security controls'),('S0667','Skill in assessing security controls'),('T0309','Assess the effectiveness of security controls') on conflict do nothing;
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values
 (74,1,'nice','K0692','patch-triage-1',1,10,8),(74,1,'nice','S0504','patch-triage-1',1,10,8),(74,2,'nice','T1119','patch-triage-2',1,10,8),(74,2,'ecsf','tasks:Assess cybersecurity risks and propose most appropriate risk treatment options, including security controls and risk mitigation and avoidance that best address the organisation’s strategy','patch-triage-2',1,10,8),
 (74,3,'nice','T0309','patch-triage-3',1,10,8),(74,3,'ecsf','tasks:Monitor effectiveness of cybersecurity controls and risk levels','patch-triage-3',1,10,8),
 (75,1,'nice','K1212','control-audit-1',1,10,8),(75,2,'nice','S0667','control-audit-2',1,10,8),(75,3,'nice','T0309','control-audit-3',1,10,8),(75,3,'ecsf','skills:Analyse business processes, assess and review software or hardware security, as well as technical and organisational controls','control-audit-3',1,10,8);
-- Validate stage shape, individual report isolation and admissible decisions for 128 pairs of synthetic identities.
do $test$
declare i int; m int; x jsonb;y jsonb;
begin
 for m in 74..75 loop
  for i in 1..128 loop
   x:=agc_ctf_private.patch_audit_case(m,'fixture-'||i);
   y:=agc_ctf_private.patch_audit_case(m,'other-'||i);
   if jsonb_array_length(x->'answers')<>3 or x->'stage2' is null or x->'stage3' is null then raise exception 'Incomplete lab %',m;end if;
   if exists(select 1 from generate_series(0,2) z where x->'answers'->>z=y->'answers'->>z) then raise exception 'Cross-identity answer collision %',m;end if;
   if exists(select 1 from jsonb_object_keys((x->'stage2')||(x->'stage3')) k where (x->'files') ? k) or exists(select 1 from jsonb_object_keys(x->'stage3') k where (x->'stage2') ? k) then raise exception 'Stage leak %',m;end if;
  end loop;
 end loop;
end $test$;
