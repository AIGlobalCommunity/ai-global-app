-- OP047-049: resource allocation, constrained routing, robust training evaluation.
create function agc_ctf_private.console_case_next(m integer, secret text) returns jsonb
language plpgsql immutable strict set search_path='' as $$
declare
 h bytea:=sha256(convert_to(secret||':console-next:'||m,'UTF8'));
 tag text:=upper(substr(encode(h,'hex'),1,6)); d int:=get_byte(h,0)%4;
 i int;j int;k int;n int;v int;w int;cost int:=0;need int; base int; good int:=0; missing int:=0; slow int:=0; dominant int; idx int;
 zones text[]:=array['EDGE','CORE','ARCH']; needs int[]:=array[0,0,0]; picked text[]:='{}';
 a text; b text; c text; id text; z text; state text; decision text; policy text; files jsonb; nextfiles jsonb; finalfiles jsonb; ans text[];
 l1 int; l2 int; improvement int; med0 int; med1 int; labels text[]:=array['LOG','ACL','ROUTE']; outids text[];
begin
 if m=47 then
  a:='service,zone,priority,demand';
  for i in 1..18 loop
   k:=1+(i-1)/6;j:=1+(i-1)%6;v:=2+get_byte(h,i)%7;
   z:=zones[k];state:=case when j<=4 then 'CRITICAL' else 'NORMAL' end;
   if j<=4 then needs[k]:=needs[k]+v;end if;
   a:=a||chr(10)||format('S-%s-%s,%s,%s,%s',tag,lpad(i::text,2,'0'),z,state,v);
  end loop;
  files:=jsonb_build_object('/evidence/services.csv',a,'/evidence/dispatch.txt','Awaria zasobów obrony. Rezerwa ma pokryć sumę demand wyłącznie usług CRITICAL w każdej ze stref EDGE, CORE, ARCH. Raport EDGE|CORE|ARCH (jednostki).');
  b:='relay,zone,capacity,cost,certified';
  for i in 1..3 loop
   j:=3+get_byte(h,18+i)%5;cost:=cost+j;id:='R-'||tag||'-'||chr(64+i);picked:=array_append(picked,id);
   b:=b||chr(10)||format('R-%s-%s,%s,%s,%s,YES',tag,chr(70+i),zones[i],needs[i]-1,j-1);
   b:=b||chr(10)||format('%s,%s,%s,%s,YES',id,zones[i],needs[i]+d,j);
   b:=b||chr(10)||format('R-%s-%s,%s,%s,%s,YES',tag,chr(74+i),zones[i],needs[i]+5,j+4);
   b:=b||chr(10)||format('R-%s-%s,%s,%s,1,NO',tag,chr(80+i),zones[i],needs[i]+20);
  end loop;
  nextfiles:=jsonb_build_object('/evidence/relays.csv',b,'/evidence/budget.txt',format('Wybierz dokładnie jeden certyfikowany przekaźnik na strefę, capacity >= jej potrzebie, koszt całkowity minimalny i <= %s. Raport trzy ID w kolejności EDGE|CORE|ARCH|KOSZT.',cost+2));
  c:='zone,window,demand,served';
  for i in 1..3 loop
   for j in 1..4 loop
    need:=needs[i]+get_byte(h,20+i+j)%3;v:=need;
    if (i+j+get_byte(h,25))%7=0 then v:=need-1;missing:=missing+1;end if;
    c:=c||chr(10)||format('%s,%s,%s,%s',zones[i],j,need,v);
   end loop;
  end loop;
  decision:=case when missing=0 then 'ACCEPT' else 'ESCALATE' end;
  finalfiles:=jsonb_build_object('/evidence/failover.csv',c,'/evidence/sla.txt','Dopuszczenie tylko przy pokryciu demand w każdym z 12 okien, bez kompensowania deficytu jednej strefy nadwyżką innej. Raport LICZBA_OKIEN_Z_DEFICYTEM|ACCEPT albo ESCALATE.');
  ans:=array[array_to_string(needs,'|'),array_to_string(picked,'|')||'|'||cost,concat_ws('|',missing,decision)];
 elsif m=48 then
  base:=2+d; l1:=3+base;l2:=7+base;
  a:='src,dst,latency,capacity,state'||chr(10)||
   format('S,A,%s,12,UP',base)||chr(10)||'A,B,2,12,UP'||chr(10)||'B,T,1,12,UP'||chr(10)||
   format('S,C,%s,12,UP',base+2)||chr(10)||'C,D,3,12,UP'||chr(10)||'D,T,2,12,UP'||chr(10)||
   'S,E,1,4,UP'||chr(10)||'E,T,1,4,UP'||chr(10)||'A,D,9,12,UP'||chr(10)||'C,B,9,12,UP'||chr(10)||'S,T,1,20,DOWN';
  files:=jsonb_build_object('/evidence/links.csv',a,'/evidence/path-policy.txt',format('Sieć jednokierunkowa. Przepływ %s wymaga capacity >= 8 na każdym odcinku UP, minimalnej sumy latency. Węzły S i T to źródło i cel. Raport trasa z węzłami rozdzielonymi >|SUMA_MS. Sprawdź również pozornie szybszy tor E.',tag));
  b:=replace(a,'A,B,2,12,UP','A,B,2,12,DOWN');
  nextfiles:=jsonb_build_object('/evidence/links-retest.csv',b,'/evidence/change.txt','Niezależna sonda wykazała utratę odcinka A-B. Ponownie wybierz najkrótszy tor S do T o capacity >= 8 i wyłącznie UP. Raport TRASA|SUMA_MS.');
  c:='sample,zone,latency,status';
  for i in 1..20 loop
   z:=zones[1+(i-1)%3];v:=l2+get_byte(h,i)%4;state:='OBSERVED';
   if (i+get_byte(h,24))%9=0 then state:='MISSING';missing:=missing+1;
   elsif v>l2+2 then slow:=slow+1;end if;
   c:=c||chr(10)||format('Q-%s-%s,%s,%s,%s',tag,lpad(i::text,2,'0'),z,case when state='MISSING' then '' else v::text end,state);
  end loop;
  decision:=case when missing<=2 and slow<=3 then 'ACCEPT' else 'HOLD' end;
  finalfiles:=jsonb_build_object('/evidence/samples.csv',c,'/evidence/acceptance.txt',format('W 20 oczekiwanych próbkach maksymalnie 2 MISSING, maksymalnie 3 zaobserwowane pomiary latency > %s ms. Nie zamieniaj braków na zero. Raport MISSING|SLOW|ACCEPT albo HOLD.',l2+2));
  ans:=array['S>A>B>T|'||l1,'S>C>D>T|'||l2,concat_ws('|',missing,slow,decision)];
 elsif m=49 then
  base:=50+get_byte(h,1)%12;med0:=base+9;
  a:='id,seconds,quality';outids:=array['Q-'||tag||'-01','Q-'||tag||'-12'];
  for i in 1..12 loop
   j:=(i*5)%12+1;
   v:=case when j=1 then base-28 when j=12 then base+60 else base+2*(j-2) end;
   a:=a||chr(10)||format('Q-%s-%s,%s,RECORDED',tag,lpad(j::text,2,'0'),v);
  end loop;
  files:=jsonb_build_object('/evidence/calibration.csv',a,'/evidence/statistics.txt','Czas reakcji w sekundach. Posortuj pomiary. Q1 i Q3 to mediany dolnej i górnej połowy (Tukey, bez mediany ogólnej przy nieparzystej liczbie). Odrzuć wartości poza Q1−1.5 IQR i Q3+1.5 IQR. Raport dwa ID odstających pomiarów rosnąco|MEDIANA_PO_OCZYSZCZENIU.');
  dominant:=1+get_byte(h,2)%3;
  b:='attempt,competency,outcome';
  for i in 1..24 loop
   k:=1+(i-1)%3;j:=1+(i-1)/3;state:=case when (k=dominant and j<=6) or (k<>dominant and j<=2) then 'FAIL' else 'PASS' end;
   b:=b||chr(10)||format('A-%s-%s,%s,%s',tag,lpad(i::text,2,'0'),labels[k],state);
  end loop;
  nextfiles:=jsonb_build_object('/evidence/attempts.csv',b,'/evidence/training.txt','Każda kompetencja ma 8 prób. Wybierz moduł o największej liczbie FAIL, podaj KOMPETENCJA|LICZBA_FAIL|MODUL. Moduły: LOG -> M-LOG; ACL -> M-ACL; ROUTE -> M-ROUTE. Nie porównuj tylko czasu.');
  improvement:=2+2*(get_byte(h,3)%5);med1:=med0-improvement;
  c:='id,seconds,outcome';
  for i in 1..12 loop
   j:=(i*5)%12+1;v:=case when j=1 then base-improvement-28 when j=12 then base-improvement+60 else base-improvement+2*(j-2) end;
   state:=case when j in (1,12) then 'UNRELIABLE' when j<=2+(get_byte(h,4)%3) then 'FAIL' else 'PASS' end;
   if j between 2 and 11 and state='PASS' then good:=good+1;end if;
   c:=c||chr(10)||format('B-%s-%s,%s,%s',tag,lpad(j::text,2,'0'),v,state);
  end loop;
  decision:=case when improvement>=6 and good>=9 then 'EXPAND' else 'REVISE' end;
  finalfiles:=jsonb_build_object('/evidence/transfer.csv',c,'/evidence/transfer-policy.txt','Niezależna próba po szkoleniu. Odrzuć odstające czasy według tej samej reguły Tukeya; licz PASS tylko dla pozostałych 10 prób. Rozszerz moduł, jeśli mediana spadła o >= 6 s i PASS >= 9. Raport MEDIANA_NOWA|SPADEK_MEDIANY|PASS|EXPAND albo REVISE.');
  ans:=array[array_to_string(outids,'|')||'|'||med0,labels[dominant]||'|6|M-'||labels[dominant],concat_ws('|',med1,improvement,good,decision)];
 else raise exception 'Unsupported console lab';end if;
 return jsonb_build_object('files',files,'stage2',nextfiles,'stage3',finalfiles,'answers',ans,'review','Połącz dane z polityką, zweryfikuj alternatywy i niezależną próbę. Oczekiwane raporty: '||array_to_string(ans,' → '));
end $$;
revoke all on function agc_ctf_private.console_case_next(integer,text) from public,anon,authenticated;
do $migration$
declare patch record; target regprocedure; def text;
begin
 for patch in select * from(values
 ('console_case','begin'||chr(10)||' if m=44 then','begin'||chr(10)||' if m between 47 and 49 then return agc_ctf_private.console_case_next(m,secret);end if;'||chr(10)||' if m=44 then'),
 ('shadow_case','m between 44 and 46','m between 44 and 49'),
 ('agc_ctf','between 13 and 46','between 13 and 49'),
 ('agc_ctf','between 26 and 46','between 26 and 49'),
 ('agc_ctf_help','between 26 and 46','between 26 and 49'),
 ('agc_ctf_help','case p_mission when 44',$h$case p_mission when 47 then (array['Zsumuj tylko CRITICAL osobno w trzech strefach.','Odrzuć przekaźniki bez certyfikatu lub z za małą pojemnością.','Porównaj koszt trzech lokalnych minimów i limit.','Sprawdź każdą parę demand i served w próbie.'])[lvl] when 48 then (array['Odczytaj graf i wymagania z path-policy.txt.','Porównaj latencję i minimalną pojemność każdego toru.','Po awarii odczytaj links-retest.csv i przelicz trasy.','Nie traktuj MISSING jako zera; porównaj liczbę opóźnień z limitem.'])[lvl] when 49 then (array['Posortuj czasy; wyznacz kwartyle metodą Tukeya.','Oblicz IQR i granice 1.5 IQR, potem medianę bez odstających.','Porównaj liczby FAIL dla kompetencji, nie czasy.','W powtórce zastosuj tę samą metodę i oba warunki odbioru.'])[lvl] when 44$h$),
 ('agc_ctf_operation_stage','between 13 and 46','between 13 and 49'),
 ('agc_ctf_operation_stage','42,43,44,45,46 then','42,43,44,45,46,47,48,49 then'),
 ('agc_ctf_operation_stage','between 44 and 46','between 44 and 49'),
 ('agc_ctf_stage_catalog','between 2 and 46','between 2 and 49'),
 ('agc_ctf_foundation_report','between 1 and 46','between 1 and 49'),
 ('record_assessment_stage','between 1 and 46','between 1 and 49')
 )v(fn,old,new) loop
 select oid::regprocedure into strict target from pg_proc where pronamespace='agc_ctf_private'::regnamespace and proname=patch.fn;
 def:=pg_get_functiondef(target);if strpos(def,patch.old)=0 then raise exception 'Unexpected implementation %: %',target,patch.old;end if;
 execute replace(def,patch.old,patch.new);
 end loop;
end $migration$;
insert into agc_ctf_private.operation_catalog(mission,title,difficulty,ready) values
 (47,'Relay Triage',8,true),(48,'Route Labyrinth',8,true),(49,'Outlier Clinic',7,true);
insert into agc_ctf_private.nice_statement_220 values
 ('T1353','Prioritize critical cyber defense infrastructure resources'),('K0754','Knowledge of resource management principles and practices'),('S0768','Skill in allocating resources'),
 ('T1442','Assess the impact of implementing and sustaining a dedicated cyber defense infrastructure'),('S0645','Skill in troubleshooting cyber defense infrastructure anomalies'),('K1329','Knowledge of impact of data sparsity'),
 ('T1415','Develop training evaluations'),('S0649','Skill in removing outliers'),('K1219','Knowledge of statistical processes') on conflict do nothing;
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values
 (47,1,'nice','K0754','critical-demand',1,10,8),(47,2,'nice','T1353','relay-allocation',1,10,8),(47,2,'nice','S0768','relay-allocation',1,10,8),(47,3,'ecsf','tasks:Monitor and assure the performance of the implemented cybersecurity controls','failover-sla',1,10,8),
 (48,1,'nice','S0645','route-diagnosis',1,10,8),(48,2,'nice','T1442','reroute-impact',1,10,8),(48,3,'nice','K1329','missing-telemetry',1,10,8),(48,3,'ecsf','tasks:Evaluate the impact of cybersecurity solutions on the design and performance of the organisation''s architecture','route-acceptance',1,10,8),
 (49,1,'nice','S0649','tukey-outlier-removal',1,10,7),(49,1,'nice','K1219','quartile-method',1,10,7),(49,2,'nice','T1415','training-evaluation',1,10,7),(49,3,'ecsf','tasks:Monitor, evaluate and report training effectiveness','training-transfer',1,10,7);
