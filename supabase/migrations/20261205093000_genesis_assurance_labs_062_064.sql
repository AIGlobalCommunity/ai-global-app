-- Private deterministic case material. Only stage-appropriate files reach the learner.
create function agc_ctf_private.dispatch_acceptance_metrics_case(m integer, secret text) returns jsonb
language plpgsql immutable strict set search_path='' as $$
declare
 h bytea:=sha256(convert_to(secret||':assurance:'||m,'UTF8')); tag text:=upper(substr(encode(h,'hex'),1,5));
 f jsonb; s jsonb; t jsonb; ans text[]; review text;
 a text;b text;c text;item text;kind text;state text;who text;
 i int;j int;k int;v int;n int;rate int;cost int;bad int:=0;tot int:=0;
 shift int:=get_byte(h,0)%12; pick int:=1+get_byte(h,1)%3; ids text[]:='{}';
begin
 if m=62 then
  a:='id,claim,audience,status,expires';b:='claim,required';
  for i in 1..4 loop b:=b||chr(10)||concat_ws(',','C'||i,case when i<=3 then 'YES' else 'NO' end);end loop;
  for i in 0..11 loop
   k:=(i+shift)%12;j:=1+k/3;n:=k%3;
   item:='E-'||tag||'-'||lpad(i::text,2,'0');
   a:=a||chr(10)||concat_ws(',',item,'C'||j,case when n=2 then 'STAFF' else 'PARTNER' end,
    case when n=1 and j%2=0 then 'DRAFT' else 'VERIFIED' end,case when n=1 and j%2=1 then 8 else 16 end);
   if j<=3 and n=0 then ids[j]:=item;end if;
  end loop;
  f:=jsonb_build_object('/evidence/claims.csv',a,'/evidence/mandate.csv',b,'/evidence/editor.txt','Godzina 12. Meldunek dla PARTNER wymaga jednego dowodu VERIFIED na każdy wymagany claim. Dowód obowiązuje do godziny expires włącznie. STAFF pozostaje wewnętrzny. Wpisz ID w kolejności C1,C2,C3.');
  -- Two competing complete briefings. A single shared annex can cover two claims.
  -- Each published field adds exposure. Restricted fields cannot be released.
  b:='field,covers,exposure,handling';k:=2+get_byte(h,8)%4;
  for i in 1..6 loop
   item:='FIELD-'||tag||'-'||i;
   b:=b||chr(10)||concat_ws(',',item,(array['C1','C2','C3','C1+C2','C2+C3','C1+C2+C3'])[i],
    (array[2,4,3,k,5,1])[i],case when i=6 then 'RESTRICTED' else 'SHARE' end);
  end loop;
  -- For k=4 the two optimal pairs cost 7; ties go to the
  -- lexicographically first list of IDs.
  c:=case when k<4 then 'FIELD-'||tag||'-3|FIELD-'||tag||'-4|'||(k+3)
    else 'FIELD-'||tag||'-1|FIELD-'||tag||'-5|7' end;
  s:=jsonb_build_object('/evidence/fields.csv',b,'/evidence/release.txt','Opublikuj pola SHARE pokrywające razem C1,C2,C3. Koszt ujawnienia to suma exposure. Wybierz minimalny koszt; w remisie pierwszą alfabetycznie listę posortowanych ID. Podaj ID pól rosnąco oddzielone |, następnie |KOSZT. Zbuduj co najmniej dwa kompletne warianty do porównania.');
  j:=1+get_byte(h,2)%3;n:=get_byte(h,3)%2;
  t:=jsonb_build_object('/evidence/amendment.csv','evidence,signature,new_status'||chr(10)||concat_ws(',',ids[j],'VALID','WITHDRAWN')||chr(10)||concat_ws(',',ids[1+j%3],'UNVERIFIED','WITHDRAWN'),
  '/evidence/replacement.csv','claim,evidence,audience,status,expires'||chr(10)||concat_ws(',','C'||j,'ALT-'||tag,case when n=1 then 'PARTNER' else 'STAFF' end,'VERIFIED',17),
  '/evidence/dispatch.txt','Godzina 14. Tylko podpis VALID wycofuje dowód. Oceń zamiennik według pierwotnych kryteriów. Raport CLAIM|ID_ZAMIENNIKA albo NONE|SEND albo HOLD.');
  ans:=array[array_to_string(ids,'|'),c,concat_ws('|','C'||j,case when n=1 then 'ALT-'||tag else 'NONE' end,case when n=1 then 'SEND' else 'HOLD' end)];
  review:='Raport partnerski musi pozostać aktualny po korekcie i dać się prześledzić do potwierdzonego materiału.';
 elsif m=63 then
  a:='build,test,observed,receipt';b:='test,maximum_ms';for j in 1..3 loop b:=b||chr(10)||concat_ws(',','T'||j,100*j);end loop;
  for i in 1..3 loop
   for j in 1..3 loop
    v:=100*j-1-get_byte(h,i+j)%20;
    if i=1+pick%3 and j=2 then v:=205;end if;
    a:=a||chr(10)||concat_ws(',','B-'||tag||'-'||i,'T'||j,v,case when i=1+(pick+1)%3 and j=3 then 'UNSIGNED' else 'SIGNED' end);
   end loop;
  end loop;
  item:='B-'||tag||'-'||pick;
  f:=jsonb_build_object('/evidence/bench.csv',a,'/evidence/limits.csv',b,'/evidence/contract.txt','Trzy wersje produktu przechodzą odbiór. Każdy z T1,T2,T3 wymaga SIGNED oraz observed <= maximum_ms. Wskaż dopuszczalny build i zapas milisekund w T2.');
  v:=1+get_byte(h,pick+2)%20;
  b:='trial,build,load,duration_s,restored';tot:=0;
  for j in 1..9 loop
   k:=(j+shift)%3;n:=3+get_byte(h,j)%15;
   b:=b||chr(10)||concat_ws(',','D'||j,case when k=2 then 'OLD' else item end,case when k=1 then 'IDLE' else 'PEAK' end,n,'YES');
   if k=0 then tot:=greatest(tot,n);end if;
  end loop;
  s:=jsonb_build_object('/evidence/recovery.csv',b,'/evidence/sla.txt','Dla zakwalifikowanego buildu analizuj tylko PEAK. Przywrócenie wymaga restored=YES i maksymalnie 12 sekund dla każdej próby. Raport LICZBA_PRÓB|NAJGORSZY_CZAS|PASS albo FAIL.');
  a:='receipt,build,profile,duration_s,signature';n:=get_byte(h,17)%2;
  for j in 1..4 loop a:=a||chr(10)||concat_ws(',','RC-'||tag||'-'||j,case when j=2 then 'OLD' else item end,case when j=3 then 'IDLE' else 'PEAK' end,9+get_byte(h,18+j)%4,case when j=1 or (j=4 and n=1) then 'SIGNED' else 'PENDING' end);end loop;
  t:=jsonb_build_object('/evidence/retest.csv',a,'/evidence/acceptance.txt','Po poprawce ostateczna bramka zastępuje wynik próby wstępnej. Wymaga DWÓCH odrębnych podpisanych pomiarów PEAK dla badanego buildu, każdy <=12 s. Wskaż build|liczba ważnych potwierdzeń|ACCEPT albo DEFER.');
  ans:=array[concat_ws('|',item,v),concat_ws('|',3,tot,case when tot<=12 then 'PASS' else 'FAIL' end),concat_ws('|',item,1+n,case when n=1 then 'ACCEPT' else 'DEFER' end)];
  review:='Próg umowny, warunki obciążenia i autentyczność pokwitowania to trzy osobne kryteria odbioru.';
 elsif m=64 then
  a:='unit,period,eligible,on_time';b:='unit,weight_pct';n:=20+get_byte(h,3)%4*10;
  b:=b||chr(10)||concat_ws(',','FAST',n)||chr(10)||concat_ws(',','SLOW',100-n);
  for i in 1..2 loop for j in 1..2 loop
   k:=case when i=j then 10 else 90 end;
   rate:=case when i=1 then 90 else 40 end-10*(j-1)+10*(get_byte(h,10)%2);
   a:=a||chr(10)||concat_ws(',',case when i=1 then 'FAST' else 'SLOW' end,case when j=1 then 'BASE' else 'NOW' end,k,k*rate/100);
  end loop;end loop;
  f:=jsonb_build_object('/evidence/performance.csv',a,'/evidence/weights.csv',b,'/evidence/board.txt','Zarząd widzi rosnący wynik obsługi alertów. KPI = 100 × suma on_time / suma eligible. Oblicz surowe procenty BASE i NOW oraz kierunek zmiany w obu zespołach oddzielnie: BOTH_UP lub BOTH_DOWN.');
  s:=jsonb_build_object('/evidence/standard.txt','Użyj stałych weights.csv dla obu okresów. Wynik ważony to suma (odsetek zespołu × waga / 100). Podaj BASE|NOW|zmiana NOW minus BASE w punktach procentowych ze znakiem.');
  a:='unit,eligible,on_time,late_import';bad:=1+get_byte(h,7)%4;
  a:=a||chr(10)||concat_ws(',','FAST',20,16,bad*5)||chr(10)||concat_ws(',','SLOW',20,6,0);
  k:=round((16::numeric/(20+bad*5)*n)+(6::numeric/20*(100-n)));
  t:=jsonb_build_object('/evidence/backfill.csv',a,'/evidence/decision.txt','Audyt odkrył late_import: dodatkowe uprawnione sprawy, wszystkie po terminie. Dodaj je tylko do mianownika danego zespołu. Użyj tych samych wag. Zaokrąglij dopiero końcowy KPI do najbliższego procentu (połówki w górę). Próg po zaokrągleniu 40%. Raport DODANE_SPRAWY|KPI|MET albo MISSED.');
  ans:=array[concat_ws('|',45+10*(get_byte(h,10)%2),75+10*(get_byte(h,10)%2),'BOTH_DOWN'),concat_ws('|',40+n/2+10*(get_byte(h,10)%2),30+n/2+10*(get_byte(h,10)%2),-10),concat_ws('|',bad*5,k,case when k>=40 then 'MET' else 'MISSED' end)];
  review:='Surowy wynik rośnie po zmianie udziału zespołów, mimo pogorszenia w obu grupach. Stałe wagi i pełny mianownik pozwalają ocenić rzeczywistą zmianę.';
 else raise exception 'Unsupported assurance lab';end if;
 return jsonb_build_object('files',f,'stage2',s,'stage3',t,'answers',ans,'review',review||' Raporty: '||array_to_string(ans,' → '));
end $$;
revoke all on function agc_ctf_private.dispatch_acceptance_metrics_case(integer,text) from public,anon,authenticated;
do $migration$
declare patch record;target regprocedure;def text;
begin
 for patch in select * from(values
 ('console_case','if m between 59 and 61 then','if m between 62 and 64 then return agc_ctf_private.dispatch_acceptance_metrics_case(m,secret);end if; if m between 59 and 61 then'),
 ('shadow_case','m between 44 and 61','m between 44 and 64'),
 ('agc_ctf','between 13 and 61','between 13 and 64'),('agc_ctf','between 26 and 61','between 26 and 64'),
 ('agc_ctf_help','between 26 and 61','between 26 and 64'),
 ('agc_ctf_help','case p_mission when 59',$h$case p_mission when 62 then (array['Sprawdź godzinę graniczną dla PARTNER.','Odrzuć nieaktualne i niepotwierdzone dowody.','Porównaj obie pary pól łączonych z pojedynczym polem.','Zamiennik musi mieć uprawnienia do tego samego odbiorcy.'])[lvl] when 63 then (array['Limit obejmuje również wartość równą progowi.','Sprawdź podpis każdego testu.','Zostaw tylko PEAK i właściwy build.','Odróżnij dwie odrębne próby od dwóch wierszy innych konfiguracji.'])[lvl] when 64 then (array['Łączny KPI jest ilorazem sum.','Oblicz kierunek w każdym zespole.','Użyj tych samych wag w obu okresach.','Spóźnione sprawy zwiększają mianownik tylko w swoim zespole.'])[lvl] when 59$h$),
 ('agc_ctf_operation_stage','between 13 and 61','between 13 and 64'),('agc_ctf_operation_stage','59,60,61 then','59,60,61,62,63,64 then'),('agc_ctf_operation_stage','between 44 and 61','between 44 and 64'),
 ('agc_ctf_stage_catalog','between 2 and 61','between 2 and 64'),('agc_ctf_foundation_report','between 1 and 61','between 1 and 64'),('record_assessment_stage','between 1 and 61','between 1 and 64')
 )v(fn,old,new) loop
 select oid::regprocedure into strict target from pg_proc where pronamespace='agc_ctf_private'::regnamespace and proname=patch.fn;
 def:=pg_get_functiondef(target);if strpos(def,patch.old)=0 then raise exception 'Unexpected implementation %: %',target,patch.old;end if;execute replace(def,patch.old,patch.new);
 end loop;
end $migration$;
insert into agc_ctf_private.operation_catalog(mission,title,difficulty,ready) values (62,'Dispatch Window',8,true),(63,'Acceptance Bay',8,true),(64,'Denominator Shift',8,true);
insert into agc_ctf_private.nice_statement_220 values ('K0968','Knowledge of analytic standards and frameworks'),('S0712','Skill in evaluating data source quality'),('T1768','Prepare threat activity reports'),('K0912','Knowledge of sustainment principles and practices'),('S0842','Skill in interpreting test results'),('T1444','Determine if products comply with cybersecurity requirements'),('K0647','Knowledge of data visualization tools and techniques'),('S0852','Skill in performing cyber defense trend analysis'),('T1650','Develop cybersecurity success metrics') on conflict do nothing;
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (62,1,'nice','K0968','partner-dispatch-1',1,10,8),(62,2,'nice','S0712','partner-dispatch-2',1,10,8),(62,3,'nice','T1768','partner-dispatch-3',1,10,8),(62,3,'ecsf','tasks:Produce actionable reports based on threat intelligence data','partner-dispatch-3',1,10,8),(63,1,'nice','K0912','acceptance-trial-1',1,10,8),(63,2,'nice','S0842','acceptance-trial-2',1,10,8),(63,3,'nice','T1444','acceptance-trial-3',1,10,8),(63,3,'ecsf','tasks:Review target of evaluation, security objectives and requirements based on the risk profile','acceptance-trial-3',1,10,8),(64,1,'nice','K0647','metric-audit-1',1,10,8),(64,2,'nice','S0852','metric-audit-2',1,10,8),(64,3,'nice','T1650','metric-audit-3',1,10,8),(64,3,'ecsf','skills:Organise and work in a systematic and deterministic way based on evidence','metric-audit-3',1,10,8);
