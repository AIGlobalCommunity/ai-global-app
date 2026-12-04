-- OP044-046: deterministic synthetic data, private expected answers and staged console evidence.
create function agc_ctf_private.console_case(m integer, secret text) returns jsonb
language plpgsql immutable strict set search_path='' as $$
declare
 h bytea:=sha256(convert_to(secret||':console-labs:'||m,'UTF8'));
 tag text:=upper(substr(encode(h,'hex'),1,6)); shift int:=get_byte(h,0)%4;
 i int; j int; k int; n int; score int; truth int; z text; id text;
 tp int:=0; fp int:=0; fn int:=0; tn int:=0; tp2 int:=0; fp2 int:=0; fn2 int:=0;
 upper_bound int:=0; violations int:=0; budget int; minutes int;
 ids text[]:='{}'; packages text[]:='{}'; steps text[]:='{}'; ans text[];
 a text; b text; c text; current_value text; required_value text; control_name text; host_name text;
 exception_id text; policy text; files jsonb; nextfiles jsonb; finalfiles jsonb; decision text;
begin
 if m=44 then
  -- Truth labels are synthetic, adjudicated OT observations. Rule R2 uniquely meets the constraints.
  n:=8+get_byte(h,1)%3;
  a:='event,zone,score,label'; b:='rule,zone,threshold'; c:='event,zone,score,label';
  for i in 1..n+18 loop
   if i<=n then z:='OT';truth:=1;score:=6+((i-1)%5)+shift;
   elsif i<=n+9 then z:='OT';truth:=0;score:=1+((i-n-1)%6)+shift;
   else z:='IT';truth:=0;score:=5+((i-n-10)%5)+shift;end if;
   id:='E-'||tag||'-'||lpad((n+19-i)::text,2,'0');
   a:=a||chr(10)||format('%s,%s,%s,%s',id,z,score,truth);
   if score>=8+shift then if truth=1 then tp:=tp+1;else fp:=fp+1;end if;
   else if truth=1 then fn:=fn+1;else tn:=tn+1;end if;end if;
   if z='OT' and score>=6+shift then if truth=1 then tp2:=tp2+1;else fp2:=fp2+1;end if;end if;
  end loop;
  b:=b||chr(10)||format('R-%s-D,IT,%s',tag,6+shift)||chr(10)||format('R-%s-B,OT,%s',tag,6+shift)||chr(10)||format('R-%s-A,ANY,%s',tag,5+shift)||chr(10)||format('R-%s-C,OT,%s',tag,8+shift);
  ans:=array[concat_ws('|',tp,fp,fn,tn),concat_ws('|','R-'||tag||'-B',tp2,fp2,0)];
  policy:=format('Kalibracja OT. Etykieta 1 oznacza potwierdzony incydent, 0 ruch prawidłowy. Alarm, gdy score >= próg oraz strefa pasuje (ANY = wszystkie). Stan bazowy ANY/%s. Wymogi: zero FN i maksymalnie 1 FP. Raportuj TP|FP|FN|TN. Nie zmieniaj etykiet referencyjnych.',8+shift);
  files:=jsonb_build_object('/evidence/policy.txt',policy,'/evidence/baseline.csv',a);
  nextfiles:=jsonb_build_object('/evidence/rules.csv',b,'/evidence/tuning.txt','Porównaj wszystkie cztery reguły z baseline.csv. Wybierz jedyną spełniającą zero FN i maks. 1 FP. Raport ID|TP|FP|FN.');
  tp:=0;fp:=0;fn:=0;
  for i in 1..16 loop
   z:=case when i<=12 then 'OT' else 'IT' end;truth:=case when i<=6 then 1 else 0 end;
   score:=case when truth=1 then 6+(i%4)+shift when z='OT' then 2+(i%4)+shift else 8+(i%3)+shift end;
   if i=1 and get_byte(h,2)%2=1 then score:=5+shift;end if;
   if i=8 then score:=6+shift;end if;
   if i=9 and get_byte(h,3)%2=1 then score:=7+shift;end if;
   c:=c||chr(10)||format('B-%s-%s,%s,%s,%s',tag,lpad(i::text,2,'0'),z,score,truth);
   if z='OT' and score>=6+shift then if truth=1 then tp:=tp+1;else fp:=fp+1;end if;
   elsif truth=1 then fn:=fn+1;end if;
  end loop;
  decision:=case when fn=0 and fp<=1 then 'DOPUSC' else 'ODROCZ' end;
  ans:=ans||array[concat_ws('|',tp,fp,fn,decision)];
  finalfiles:=jsonb_build_object('/evidence/blind.csv',c,'/evidence/acceptance.txt','Niezależna próbka: zastosuj regułę wybraną w etapie 2, bez dostrajania. Warunki odbioru: FN=0 oraz FP<=1. Raport TP|FP|FN|DOPUSC lub ODROCZ.');
 elsif m=45 then
  -- Inventory and role-specific baseline; an approved exception is a deliberate decoy.
  a:='id,host,role,control,value'; b:='id,controls,minutes,reboot'; c:='test,host,required,observed';
  exception_id:='C-'||tag||'-'||lpad((1+((4-shift)%4))::text,2,'0');
  for i in 1..24 loop
   j:=1+(i-1)%6;k:=1+(i-1)/6;
   id:='C-'||tag||'-'||lpad(i::text,2,'0');host_name:='HOST-'||k;
   z:=case when k=4 then 'LAB' else 'PROD' end;
   control_name:=(array['SSH_PASSWORD','AUDIT','PATCH','ADMIN','BACKUP','FIREWALL'])[j];
   required_value:=(array['OFF','ON','CURRENT','RESTRICTED','VERIFIED','ON'])[j];
   current_value:=required_value;
   if (i+shift)%4=0 or id=exception_id then
    current_value:=(array['ON','OFF','OLD','OPEN','MISSING','OFF'])[j];
    if id<>exception_id then ids:=array_append(ids,id);end if;
   end if;
   a:=a||chr(10)||format('%s,%s,%s,%s,%s',id,host_name,z,control_name,current_value);
  end loop;
  -- Exception may overlap a seeded deviation; ensure exactly six non-exempt deviations.
  n:=cardinality(ids);
  if n<>6 then
   id:='C-'||tag||'-'||lpad((24-shift-1)::text,2,'0');
   -- This branch is avoided by the exception index chosen below; fail closed if generator changes.
   raise exception 'Unexpected hardening inventory size %',n;
  end if;
  policy:='Wszystkie hosty: SSH_PASSWORD=OFF; AUDIT=ON; PATCH=CURRENT; ADMIN=RESTRICTED; BACKUP=VERIFIED; FIREWALL=ON. Wyjątki obowiązują tylko dla dokładnego ID, do końca okna. Wypisz wszystkie niezgodności poza ważnym wyjątkiem, rosnąco po ID, oddzielone |.';
  files:=jsonb_build_object('/evidence/policy.txt',policy,'/evidence/inventory.csv',a,'/evidence/exceptions.csv','id,status,expiry'||chr(10)||exception_id||',APPROVED,WINDOW_END'||chr(10)||'C-OLD-99,EXPIRED,PREVIOUS_WINDOW');
  minutes:=0;
  for i in 1..3 loop
   id:='P-'||tag||'-'||chr(64+i); packages:=array_append(packages,id);
   j:=3+i+get_byte(h,i)%2;minutes:=minutes+j;
   b:=b||chr(10)||format('%s,%s+%s,%s,NO',id,ids[2*i-1],ids[2*i],j);
   b:=b||chr(10)||format('P-%s-%s,%s+%s,%s,YES',tag,chr(70+i),ids[2*i-1],ids[2*i],2);
   b:=b||chr(10)||format('P-%s-%s,%s+%s,%s,NO',tag,chr(74+i),ids[2*i-1],ids[2*i],j+5);
  end loop;
  ans:=array[array_to_string(ids,'|'),array_to_string(packages,'|')||'|'||minutes];
  nextfiles:=jsonb_build_object('/evidence/packages.csv',b,'/evidence/change-window.txt',format('Zastosuj dokładnie 3 pakiety pokrywające wszystkie niezgodności bez restartu, bez powtórzeń, w limicie %s min. Raport: 3 ID pakietów rosnąco|SUMA_MIN.',minutes+1));
  violations:=0;
  for i in 1..12 loop
   current_value:='PASS';
   if (i=3 and get_byte(h,4)%2=1) or (i=10 and get_byte(h,5)%2=1) then current_value:='FAIL';violations:=violations+1;end if;
   c:=c||chr(10)||format('V-%s-%s,HOST-%s,PASS,%s',tag,lpad(i::text,2,'0'),1+(i-1)/3,current_value);
  end loop;
  decision:=case when violations=0 then 'ZATWIERDZ' else 'COFNIJ' end;
  ans:=ans||array[concat_ws('|',12-violations,violations,decision)];
  finalfiles:=jsonb_build_object('/evidence/verification.csv',c,'/evidence/acceptance.txt','Wymagaj PASS wszystkich 12 niezależnych testów po zmianie. Raport LICZBA_PASS|LICZBA_FAIL|ZATWIERDZ albo COFNIJ.');
 elsif m=46 then
  -- Scope selection, ordered dependencies and aggregate uncertainty budget.
  a:='asset,zone,critical,version,exposure';b:='action,task,after,minutes,approval';c:='zone,measurement,observed,margin,access';
  for i in 1..18 loop
   k:=1+(i-1)/6;j:=1+(i-1)%6;z:=(array['EDGE','CORE','ARCHIVE'])[k];
   id:='N-'||tag||'-'||lpad(i::text,2,'0');
   if j=1+((get_byte(h,k)+shift)%3) then ids:=array_append(ids,id);a:=a||chr(10)||format('%s,%s,YES,V1,EXPOSED',id,z);
   elsif j%3=0 then a:=a||chr(10)||format('%s,%s,YES,V2,EXPOSED',id,z);
   elsif j%2=0 then a:=a||chr(10)||format('%s,%s,NO,V1,EXPOSED',id,z);
   else a:=a||chr(10)||format('%s,%s,YES,V1,ISOLATED',id,z);end if;
  end loop;
  files:=jsonb_build_object('/evidence/assets.csv',a,'/evidence/scope.txt','Zmiana obejmuje wyłącznie zasoby krytyczne z wersją V1 i ekspozycją EXPOSED. Wybierz wszystkie właściwe zasoby. Podaj ich ID rosnąco po identyfikatorze, oddzielone |.');
  for i in 1..5 loop steps:=array_append(steps,'A-'||tag||'-'||lpad((1+((i*3+shift)%5))::text,2,'0'));end loop;
  minutes:=0;
  for i in 1..5 loop
   j:=2+get_byte(h,i+5)%4;minutes:=minutes+j;
   b:=b||chr(10)||format('%s,%s,%s,%s,YES',steps[i],(array['BACKUP','LIMIT_ACCESS','UPDATE_RULES','VERIFY','RELEASE'])[i],case when i=1 then 'START' else steps[i-1] end,j);
   b:=b||chr(10)||format('X-%s-%s,%s,START,1,NO',tag,i,(array['SKIP_BACKUP','OPEN_ACCESS','UNSIGNED_RULE','SKIP_VERIFY','FORCE_RELEASE'])[i]);
  end loop;
  nextfiles:=jsonb_build_object('/evidence/actions.csv',b,'/evidence/change.txt',format('Wykonaj zatwierdzony łańcuch BACKUP → LIMIT_ACCESS → UPDATE_RULES → VERIFY → RELEASE. Każda czynność wymaga zaliczonej zależności AFTER. Limit %s min. Raport pięć ID w kolejności wykonania|SUMA_MIN.',minutes+2));
  ans:=array[array_to_string(ids,'|'),array_to_string(steps,'|')||'|'||minutes];
  for i in 1..9 loop
   z:=(array['EDGE','CORE','ARCHIVE'])[1+(i-1)/3];
   j:=1+get_byte(h,i+11)%4;k:=1+get_byte(h,i+20)%3;
   current_value:=case when i=5 and get_byte(h,4)%3=0 then 'OPEN' else 'LIMITED' end;
   upper_bound:=upper_bound+j+k;violations:=violations+case when current_value='OPEN' then 1 else 0 end;
   c:=c||chr(10)||format('%s,M-%s-%s,%s,%s,%s',z,tag,i,j,k,current_value);
  end loop;
  budget:=upper_bound+case when get_byte(h,3)%2=0 then 2 else -2 end;
  decision:=case when upper_bound<=budget and violations=0 then 'RELEASE' else 'ROLLBACK' end;
  ans:=ans||array[concat_ws('|',upper_bound,violations,decision)];
  finalfiles:=jsonb_build_object('/evidence/measurements.csv',c,'/evidence/acceptance.txt',format('Konserwatywny łączny górny budżet: suma observed+margin dla wszystkich 9 niezależnych pomiarów <= %s; każdy access musi być LIMITED. Raport SUMA_GORNA|LICZBA_NARUSZEN|RELEASE albo ROLLBACK.',budget));
 else raise exception 'Unsupported console lab';end if;
 return jsonb_build_object('files',files,'stage2',nextfiles,'stage3',finalfiles,'answers',ans,'review','Porównaj dowody z polityką, zweryfikuj plan zmiany i niezależną próbę. Oczekiwane raporty: '||array_to_string(ans,' → '));
end $$;
revoke all on function agc_ctf_private.console_case(integer,text) from public,anon,authenticated;

do $migration$
declare patch record; target regprocedure; def text;
begin
 for patch in select * from(values
 ('shadow_case','if m=43 then','if m between 44 and 46 then return agc_ctf_private.console_case(m,secret);end if; if m=43 then'),
 ('agc_ctf','between 13 and 43','between 13 and 46'),
 ('agc_ctf','between 26 and 43','between 26 and 46'),
 ('agc_ctf_help','between 26 and 43','between 26 and 46'),
 ('agc_ctf_help','case p_mission when 43',$h$case p_mission when 44 then (array['Użyj scan i connect archive; odczytaj policy.txt.','Porównaj strefę, próg i etykietę referencyjną.','Przetestuj każdą regułę osobno poleceniem sensorcheck.','Na ślepej próbie zachowaj wybraną regułę, nie dostrajaj.'])[lvl] when 45 then (array['Porównaj kontrolę z wartością w polityce.','Wyjątek obowiązuje tylko dla dokładnego ID.','Sprawdź pary ID, limit i zakaz restartu.','Zlicz PASS oraz FAIL w niezależnej próbie.'])[lvl] when 46 then (array['Filtruj zasoby według trzech warunków jednocześnie.','Odrzuć czynności bez zatwierdzenia.','Śledź zależność AFTER i sumuj minuty.','Dodaj margines do każdego pomiaru; każde OPEN blokuje wdrożenie.'])[lvl] when 43$h$),
 ('agc_ctf_operation_stage','between 13 and 43','between 13 and 46'),
 ('agc_ctf_operation_stage','when 26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43 then','when 26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43,44,45,46 then'),
 ('agc_ctf_operation_stage','return jsonb_build_object(''supplement'',case',$h$return jsonb_build_object('stageFiles',case when p_mission between 44 and 46 and s>=2 then (agc_ctf_private.console_case(p_mission,r.secret)->'stage2')||(agc_ctf_private.console_case(p_mission,r.secret)->'stage3') when p_mission between 44 and 46 and s>=1 then agc_ctf_private.console_case(p_mission,r.secret)->'stage2' end,'supplement',case when p_mission between 44 and 46 and s=1 then 'Nowe pliki etapu 2 są dostępne na archive:/evidence. Użyj konsoli.' when p_mission between 44 and 46 and s>=2 then 'Niezależne dowody etapu 3 są dostępne na archive:/evidence. Użyj konsoli.'$h$),
 ('agc_ctf_stage_catalog','between 2 and 43','between 2 and 46'),
 ('agc_ctf_foundation_report','between 1 and 43','between 1 and 46'),
 ('record_assessment_stage','between 1 and 43','between 1 and 46')
 )v(fn,old,new) loop
 select oid::regprocedure into strict target from pg_proc where pronamespace='agc_ctf_private'::regnamespace and proname=patch.fn;
 def:=pg_get_functiondef(target);if strpos(def,patch.old)=0 then raise exception 'Unexpected implementation %: %',target,patch.old;end if;
 execute replace(def,patch.old,patch.new);
 end loop;
end $migration$;
insert into agc_ctf_private.operation_catalog(mission,title,difficulty,ready) values
 (44,'Sensor Academy',7,true),(45,'Hardening Grid',8,true),(46,'Shield Rollout',8,true);
insert into agc_ctf_private.nice_statement_220 values
 ('T1387','Validate intrusion detection system alerts'),('S0592','Skill in tuning network sensors'),('K1308','Knowledge of OT network detection tools and techniques'),
 ('T1579','Maintain system and server configurations'),('S0643','Skill in applying hardening techniques'),('K0837','Knowledge of hardening tools and techniques'),
 ('T1352','Coordinate critical cyber defense infrastructure protection measures'),('T1111','Administer rule and signature updates for specialized cyber defense applications'),('S0552','Skill in applying host access controls'),('K1343','Knowledge of uncertainty measurement principles and practices') on conflict do nothing;
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values
 (44,1,'nice','T1387','baseline-alert-validation',1,10,7),(44,1,'nice','K1308','ot-sensor-policy',1,10,7),(44,2,'nice','S0592','sensor-tuning',1,10,7),(44,3,'ecsf','tasks:Measure cybersecurity incidents detection and response effectiveness','blind-sensor-trial',1,10,7),
 (45,1,'nice','K0837','hardening-policy-audit',1,10,8),(45,2,'nice','T1579','maintenance-plan',1,10,8),(45,2,'nice','S0643','hardening-package-selection',1,10,8),(45,3,'ecsf','tasks:Securely configure systems, services and products','hardening-verification',1,10,8),
 (46,1,'nice','T1352','critical-scope',1,10,8),(46,2,'nice','T1111','rule-update-plan',1,10,8),(46,2,'nice','S0552','access-control-change',1,10,8),(46,3,'nice','K1343','uncertainty-budget',1,10,8),(46,3,'ecsf','tasks:Coordinate the development, integration and maintenance of cybersecurity components ensuring the cybersecurity specifications','rollout-acceptance',1,10,8);
