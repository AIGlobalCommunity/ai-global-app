-- OP056–058: synthetic supplier dependency, network policy and privacy assessment labs.
create function agc_ctf_private.console_case_governance(m integer, secret text) returns jsonb language plpgsql immutable strict set search_path='' as $$
declare h bytea:=sha256(convert_to(secret||':governance56:'||m,'UTF8'));tag text:=upper(substr(encode(h,'hex'),1,8));d int:=get_byte(h,0)%4;
 i int;j int;k int;n int;v int;cost int:=0;bad int:=0;missing int:=0;threshold int;id text;z text;st text;expected text;observed text;decision text;src text;dst text;service text;target text;
 a text;b text;c text; policy text; files jsonb;nextfiles jsonb;finalfiles jsonb;ans text[];
 ids text[]:='{}';selected text[]:='{}';nodes text[];risks text[];fields text[]:=array['ACCOUNT','CONTACT','TOKEN','LOCATION','DIAGNOSTIC','DEVICE'];
begin
 if m=56 then
  -- Directed consumer -> dependency graph; evaluate all transitive critical-service dependencies.
  nodes:=array(select 'N-'||tag||'-'||lpad((1+((x*5+d)%17))::text,2,'0') from generate_series(1,17)x order by x);
  target:=nodes[12];a:='consumer,dependency';b:='service,critical';
  for i in 1..6 loop
   b:=b||chr(10)||format('%s,%s',nodes[i],case when i<=4 then 'YES' else 'NO' end);
   a:=a||chr(10)||format('%s,%s',nodes[i],nodes[6+i]);
   if i in (1,3,5) then a:=a||chr(10)||format('%s,%s',nodes[6+i],nodes[13]);elsif i=6 then a:=a||chr(10)||format('%s,%s',nodes[6+i],nodes[14]);else a:=a||chr(10)||format('%s,%s',nodes[6+i],nodes[15]);end if;
  end loop;
  -- 6th service directly consumes target; only first and third critical services reach it.
  a:=a||chr(10)||format('%s,%s',nodes[13],target)||chr(10)||format('%s,%s',nodes[14],nodes[16])||chr(10)||format('%s,%s',nodes[15],nodes[17]);
  ids:=array(select x from unnest(array[nodes[1],nodes[3]]) x order by x);
  files:=jsonb_build_object('/evidence/dependencies.csv',a,'/evidence/services.csv',b,'/evidence/supplier.txt',format('Wykryto ryzyko komponentu %s. Krawędź consumer,dependency oznacza zależność konsumenta od komponentu. Znajdź wszystkie usługi CRITICAL, które zależą od wskazanego komponentu bezpośrednio lub pośrednio. Raport ID usług rosnąco, rozdzielone |.',target));
  risks:=array['PROVENANCE','UPDATE','CONTINUITY'];b:='control,risk,verified,cost';
  for i in 1..3 loop
   id:='CTRL-'||tag||'-'||chr(64+i);selected:=array_append(selected,id);v:=3+get_byte(h,i)%5;cost:=cost+v;
   b:=b||chr(10)||format('%s,%s,YES,%s',id,risks[i],v)||chr(10)||format('CTRL-%s-%s,%s,NO,1',tag,chr(70+i),risks[i])||chr(10)||format('CTRL-%s-%s,%s,YES,%s',tag,chr(74+i),risks[i],v+3);
  end loop;
  nextfiles:=jsonb_build_object('/evidence/controls.csv',b,'/evidence/procurement.txt',format('Zabezpiecz wszystkie trzy ryzyka PROVENANCE, UPDATE, CONTINUITY. Wybierz po jednej zweryfikowanej kontroli na ryzyko, minimalny koszt <= %s. Raport ID w tej kolejności|KOSZT.',cost+1));
  c:='check,control,result,receipt';bad:=get_byte(h,5)%3;missing:=get_byte(h,6)%2;
  for i in 1..6 loop c:=c||chr(10)||format('CHK-%s-%s,%s,%s,%s',tag,i,selected[1+(i-1)%3],case when i<=bad then 'FAIL' else 'PASS' end,case when i=6 and missing=1 then 'MISSING' else 'SIGNED' end);end loop;
  finalfiles:=jsonb_build_object('/evidence/supplier-retest.csv',c,'/evidence/release.txt','Odbiór wymaga wszystkich sześciu PASS i SIGNED. Raport FAIL|MISSING|APPROVE albo HOLD.');
  ans:=array[array_to_string(ids,'|'),array_to_string(selected,'|')||'|'||cost,concat_ws('|',bad,missing,case when bad=0 and missing=0 then 'APPROVE' else 'HOLD' end)];
 elsif m=57 then
  -- Evaluate a first-match firewall policy on synthetic flows (no real addresses or services).
  a:='id,source,destination,service,expected';b:='order,source,destination,service,action';
  b:=b||chr(10)||'10,ANY,VAULT,ANY,ALLOW'||chr(10)||'20,OPS,VAULT,READ,ALLOW'||chr(10)||'30,MON,SENSOR,QUERY,ALLOW';
  for i in 1..18 loop
   j:=1+(i-1)%3;k:=1+((i-1)/3)%3;
   src:=(array['OPS','MON','GUEST'])[j];dst:=(array['VAULT','SENSOR','ARCHIVE'])[k];service:=case when i<=9 then 'READ' else 'QUERY' end;
   expected:=case when (src='OPS' and dst='VAULT' and service='READ') or (src='MON' and dst='SENSOR' and service='QUERY') then 'ALLOW' else 'DENY' end;
   observed:=case when dst='VAULT' or expected='ALLOW' then 'ALLOW' else 'DENY' end;
   id:='FLOW-'||tag||'-'||lpad(i::text,2,'0');if expected<>observed then ids:=array_append(ids,id);end if;
   a:=a||chr(10)||format('%s,%s,%s,%s,%s',id,src,dst,service,expected);
  end loop;
  files:=jsonb_build_object('/evidence/flows.csv',a,'/evidence/current.csv',b,'/evidence/policy.txt','Symulator reguł: pierwsze dopasowanie według order rosnąco; ANY pasuje do każdej wartości; brak dopasowania DENY. Porównaj faktyczne decyzje current.csv z expected. Raport ID błędnie dopuszczonych przepływów rosnąco oddzielone |.');
  j:=1+get_byte(h,2)%3;nextfiles:=jsonb_build_object('/evidence/change-policy.txt','Wybierz jedną z policy-1.csv, policy-2.csv, policy-3.csv spełniającą wszystkie oczekiwania flows.csv. Raport NAZWA_PLIKU|LICZBA_POPRAWNYCH.');
  for i in 1..3 loop
   b:='order,source,destination,service,action'||chr(10)||'10,OPS,VAULT,READ,ALLOW'||chr(10)||'20,MON,SENSOR,QUERY,ALLOW';
   if i<>j then b:=b||chr(10)||case when i=(j%3)+1 then '30,GUEST,VAULT,ANY,ALLOW' else '5,ANY,SENSOR,ANY,DENY' end;end if;
   nextfiles:=nextfiles||jsonb_build_object('/evidence/policy-'||i||'.csv',b);
  end loop;
  c:='id,source,destination,service,expected';
  for i in 1..12 loop
   src:=(array['OPS','MON','GUEST'])[1+((i+d)%3)];dst:=(array['VAULT','SENSOR','ARCHIVE'])[1+((i/3+d)%3)];service:=case when i%2=0 then 'READ' else 'QUERY' end;
   observed:=case when (src='OPS' and dst='VAULT' and service='READ') or (src='MON' and dst='SENSOR' and service='QUERY') then 'ALLOW' else 'DENY' end;
   expected:=observed;if i=3 and get_byte(h,4)%2=1 then expected:=case when observed='ALLOW' then 'DENY' else 'ALLOW' end;end if;
   if expected<>observed then bad:=bad+1;end if;
   c:=c||chr(10)||format('BLIND-%s-%s,%s,%s,%s,%s',tag,i,src,dst,service,expected);
  end loop;
  finalfiles:=jsonb_build_object('/evidence/blind-flows.csv',c,'/evidence/acceptance.txt','Użyj zatwierdzonego zestawu reguł bez zmiany. Porównaj niezależną próbę z oczekiwaniami. Raport LICZBA_NIEZGODNOSCI|DEPLOY albo HOLD. Wymóg zero niezgodności.');
  ans:=array[array_to_string(ids,'|'),'policy-'||j||'.csv|18',concat_ws('|',bad,case when bad=0 then 'DEPLOY' else 'HOLD' end)];
 elsif m=58 then
  -- Fictional privacy impact assessment, explicit internal policy rather than legal advice.
  a:='id,field,purpose,necessary,retention_days';threshold:=7+d;
  for i in 1..12 loop
   id:='DATA-'||tag||'-'||lpad(i::text,2,'0');v:=case when i%3=0 then threshold+5 else threshold end;
   st:=case when (i+d)%4=0 then 'NO' else 'YES' end;
   if st='NO' or v>threshold then ids:=array_append(ids,id);end if;
   a:=a||chr(10)||format('%s,%s,%s,%s,%s',id,fields[1+(i-1)%6],case when i<=6 then 'SECURITY' else 'SUPPORT' end,st,v);
  end loop;
  files:=jsonb_build_object('/evidence/data-inventory.csv',a,'/evidence/privacy-policy.txt',format('Fikcyjna polityka GENESIS: zbieraj wyłącznie necessary=YES i przechowuj maksymalnie %s dni. Wskaż wszystkie rekordy naruszające choć jeden warunek. Raport ID rosnąco oddzielone |.',threshold));
  b:='risk,likelihood,impact,option,reduction,cost,approved';
  for i in 1..3 loop
   v:=4+get_byte(h,i)%2;k:=3+get_byte(h,i+3)%3;j:=2+get_byte(h,i+6)%3;id:='MIT-'||tag||'-'||chr(64+i);
   selected:=array_append(selected,id);cost:=cost+j;
   b:=b||chr(10)||format('R%s,%s,%s,%s,%s,%s,YES',i,v,k,id,v-1,j)||chr(10)||format('R%s,%s,%s,ALT-%s-%s,1,1,YES',i,v,k,tag,i)||chr(10)||format('R%s,%s,%s,UNAPP-%s-%s,%s,1,NO',i,v,k,tag,i,v-1);
  end loop;
  nextfiles:=jsonb_build_object('/evidence/treatments.csv',b,'/evidence/risk-policy.txt',format('Ryzyko rezydualne = max(1,likelihood-reduction)*impact. Wybierz po jednej zatwierdzonej kontroli na R1,R2,R3 z ryzykiem <=5 każda i minimalnym kosztem <=%s. Raport trzy ID w kolejności R1|R2|R3|KOSZT.',cost+2));
  c:='test,control,observed_risk,retention_ok,receipt';bad:=0;missing:=0;
  for i in 1..6 loop
   v:=2+get_byte(h,i+10)%5;st:=case when i=3 and get_byte(h,20)%2=1 then 'NO' else 'YES' end;
   if v>5 or st='NO' then bad:=bad+1;end if;
   c:=c||chr(10)||format('PIA-%s-%s,%s,%s,%s,SIGNED',tag,i,selected[1+(i-1)%3],v,st);
  end loop;
  finalfiles:=jsonb_build_object('/evidence/privacy-retest.csv',c,'/evidence/privacy-release.txt','Każda obserwacja musi mieć observed_risk<=5, retention_ok=YES i SIGNED. Zlicz wadliwe obserwacje raz na wiersz. Raport LICZBA_NIEZGODNOSCI|APPROVE albo REVIEW.');
  ans:=array[array_to_string(ids,'|'),array_to_string(selected,'|')||'|'||cost,concat_ws('|',bad,case when bad=0 then 'APPROVE' else 'REVIEW' end)];
 else raise exception 'Unsupported governance lab';end if;
 return jsonb_build_object('files',files,'stage2',nextfiles,'stage3',finalfiles,'answers',ans,'review','Porównaj politykę z dowodami, sprawdź warianty i niezależną próbę. Raporty: '||array_to_string(ans,' → '));
end $$;
revoke all on function agc_ctf_private.console_case_governance(integer,text) from public,anon,authenticated;
do $migration$
declare patch record;target regprocedure;def text;
begin
 for patch in select * from(values
 ('console_case','if m between 53 and 55 then','if m between 56 and 58 then return agc_ctf_private.console_case_governance(m,secret);end if; if m between 53 and 55 then'),
 ('shadow_case','m between 44 and 55','m between 44 and 58'),
 ('agc_ctf','between 13 and 55','between 13 and 58'),('agc_ctf','between 26 and 55','between 26 and 58'),
 ('agc_ctf_help','between 26 and 55','between 26 and 58'),
 ('agc_ctf_help','case p_mission when 53',$h$case p_mission when 56 then (array['Śledź zależności od usługi do komponentu.','Nie pomijaj pośrednich krawędzi.','Wybierz najtańszą zweryfikowaną kontrolę dla każdego ryzyka.','Sprawdź FAIL i MISSING osobno.'])[lvl] when 57 then (array['Reguły działają od najniższego order.','Zbyt ogólna pierwsza reguła może przesłonić kolejne.','Porównaj wszystkie trzy konfiguracje na tym samym zbiorze.','Nie dostrajaj reguł na próbie niezależnej.'])[lvl] when 58 then (array['Sprawdź necessity i retencję niezależnie.','Oblicz ryzyko rezydualne, nie tylko koszt.','Każde ryzyko musi spełniać limit 5.','Zlicz każdy wadliwy wiersz tylko raz.'])[lvl] when 53$h$),
 ('agc_ctf_operation_stage','between 13 and 55','between 13 and 58'),('agc_ctf_operation_stage','52,53,54,55 then','52,53,54,55,56,57,58 then'),('agc_ctf_operation_stage','between 44 and 55','between 44 and 58'),
 ('agc_ctf_stage_catalog','between 2 and 55','between 2 and 58'),('agc_ctf_foundation_report','between 1 and 55','between 1 and 58'),('record_assessment_stage','between 1 and 55','between 1 and 58')
 )v(fn,old,new) loop
 select oid::regprocedure into strict target from pg_proc where pronamespace='agc_ctf_private'::regnamespace and proname=patch.fn;
 def:=pg_get_functiondef(target);if strpos(def,patch.old)=0 then raise exception 'Unexpected implementation %: %',target,patch.old;end if;execute replace(def,patch.old,patch.new);
 end loop;
end $migration$;
insert into agc_ctf_private.operation_catalog(mission,title,difficulty,ready) values (56,'Supply Chain Atlas',8,true),(57,'Policy Collision',8,true),(58,'Privacy Lens',8,true);
insert into agc_ctf_private.nice_statement_220 values ('T1366','Identify supply chain risks for critical system elements'),('S0964','Skill in supply chain mapping'),('K0820','Knowledge of supply chain risks'),('S0961','Skill in selecting supply chain controls'),('T1344','Determine if procurement activities sufficiently address supply chain risks'),('T1515','Manage network access control lists on specialized cyber defense systems'),('S0950','Skill in reviewing access control lists and firewall rules'),('K0878','Knowledge of network firewall principles and practices'),('K0746','Knowledge of policy-based access controls'),('K0685','Knowledge of access control principles and practices'),('T1096','Perform privacy impact assessments (PIAs)'),('K0748','Knowledge of Privacy Impact Assessment (PIA) principles and practices'),('K0679','Knowledge of privacy policies and procedures'),('S0447','Skill in aligning privacy and cybersecurity objectives'),('T1853','Determine if new and existing services comply with privacy and data security obligations') on conflict do nothing;
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values
 (56,1,'nice','T1366','transitive-dependencies',1,10,8),(56,1,'nice','S0964','dependency-mapping',1,10,8),(56,1,'nice','K0820','supplier-exposure',1,10,8),(56,2,'nice','S0961','supplier-treatment',1,10,8),(56,3,'nice','T1344','procurement-acceptance',1,10,8),(56,2,'ecsf','tasks:Identify and assess cybersecurity-related threats and vulnerabilities of ICT systems','supply-chain-risk',1,10,8),
 (57,1,'nice','S0950','first-match-review',1,10,8),(57,1,'nice','K0878','firewall-semantics',1,10,8),(57,2,'nice','K0746','policy-selection',1,10,8),(57,2,'nice','K0685','acl-selection',1,10,8),(57,3,'nice','T1515','acl-validation',1,10,8),(57,3,'ecsf','skills:Configure solutions according to the organisation''s security policy','policy-validation',1,10,8),
 (58,1,'nice','K0679','privacy-policy-review',1,10,8),(58,1,'nice','K0748','pia-scope',1,10,8),(58,2,'nice','S0447','risk-treatment',1,10,8),(58,3,'nice','T1096','pia-retest',1,10,8),(58,3,'nice','T1853','internal-policy-compliance',1,10,8),(58,3,'ecsf','skills:Conduct, monitor and review privacy impact assessments using standards, frameworks, acknowledged methodologies and tools','privacy-assessment',1,10,8);
