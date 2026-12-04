-- OP050-052: risk-based acceptance, monitoring rule laboratory, forensic acquisition.
create function agc_ctf_private.console_case_final(m integer, secret text) returns jsonb language plpgsql immutable strict set search_path='' as $$
declare h bytea:=sha256(convert_to(secret||':trust-labs:'||m,'UTF8')); tag text:=upper(substr(encode(h,'hex'),1,6)); d int:=get_byte(h,0)%4;
 i int;j int;k int;v int;n int;limitv int; cost int:=0; good int:=0; bad int:=0; fn int:=0; fp int:=0; tp int:=0; tn int:=0; threshold int;
 a text;b text;c text;id text;z text;state text;decision text;payload text;digest text;choice text;sourceid text;wsid text;validid text;
 ids text[]:='{}';selected text[]:='{}';ans text[]; files jsonb;nextfiles jsonb;finalfiles jsonb;
 controls text[]:=array['AUTH','SEGMENT','LOG','BACKUP'];groups text[]:=array['EDGE','CORE','ARCH']; modes text[]:=array['INFO','WARN','ERROR'];
begin
 if m=50 then
  a:='id,asset,control,risk,mandatory';
  for i in 1..16 loop
   j:=1+(i-1)%4;k:=1+(i-1)/4;id:='REQ-'||tag||'-'||lpad(i::text,2,'0');
   v:=case when j=1+(k+d)%4 then 8+d%2 else 2+(i%5) end;
   state:=case when v>=8 then 'YES' else 'NO' end;
   if v>=8 then ids:=array_append(ids,id);end if;
   a:=a||chr(10)||format('%s,SYS-%s,%s,%s,%s',id,k,controls[j],v,state);
  end loop;
  files:=jsonb_build_object('/evidence/requirements.csv',a,'/evidence/criteria.txt','Kwalifikacja techniczna czterech systemów. Zakres obowiązkowy: risk>=8 oraz mandatory=YES. Wskaż wszystkie właściwe ID, rosnąco, rozdzielone |.');
  b:='test,requirement,independent,coverage,minutes';cost:=0;
  for i in 1..4 loop
   v:=3+get_byte(h,i)%5;cost:=cost+v;id:='TEST-'||tag||'-'||chr(64+i);selected:=array_append(selected,id);
   b:=b||chr(10)||format('%s,%s,YES,FULL,%s',id,ids[i],v);
   b:=b||chr(10)||format('TEST-%s-%s,%s,NO,FULL,1',tag,chr(70+i),ids[i]);
   b:=b||chr(10)||format('TEST-%s-%s,%s,YES,PARTIAL,2',tag,chr(74+i),ids[i]);
   b:=b||chr(10)||format('TEST-%s-%s,%s,YES,FULL,%s',tag,chr(80+i),ids[i],v+4);
  end loop;
  nextfiles:=jsonb_build_object('/evidence/test-catalog.csv',b,'/evidence/test-plan.txt',format('Wybierz po jednym niezależnym teście FULL dla każdego wymagania. Minimalizuj czas, limit %s min. Raport 4 ID testów w kolejności ID wymagań|SUMA_MIN.',cost+2));
  c:='test,run,expected,observed,evidence';
  for i in 1..4 loop for j in 1..3 loop
   state:=case when (i*3+j+get_byte(h,8))%7=0 then 'FAIL' else 'PASS' end;
   choice:=case when (i+j+get_byte(h,9))%6=0 then 'MISSING' else 'SIGNED' end;
   if state='FAIL' then bad:=bad+1;end if;if choice='MISSING' then fn:=fn+1;end if;
   c:=c||chr(10)||format('%s,%s,PASS,%s,%s',selected[i],j,state,choice);
  end loop;end loop;
  decision:=case when bad=0 and fn=0 then 'ACCEPT' else 'HOLD' end;
  finalfiles:=jsonb_build_object('/evidence/observations.csv',c,'/evidence/acceptance.txt','Każda z 12 obserwacji ma mieć observed=PASS oraz evidence=SIGNED. Zlicz oddzielnie FAIL i MISSING, nawet jeśli występują w jednym wierszu. Raport FAIL|MISSING|ACCEPT albo HOLD.');
  ans:=array[array_to_string(ids,'|'),array_to_string(selected,'|')||'|'||cost,concat_ws('|',bad,fn,decision)];
 elsif m=51 then
  threshold:=4+d; z:=groups[1+get_byte(h,1)%3];state:=modes[2+get_byte(h,2)%2];
  -- Rule DSL: zone equality AND severity equality AND count >= threshold. Include contrast examples.
  a:='id,zone,severity,count,expected';
  for i in 1..24 loop
   choice:=case when i<=12 then z when i%2=0 then groups[1+(array_position(groups,z)%3)] else z end;
   id:='EV-'||tag||'-'||lpad(i::text,2,'0');
   payload:=case when i<=12 or i%2=0 then state else 'INFO' end;
   v:=case when i=1 then threshold-1 when i=2 then threshold when i<=12 then threshold+((i%5)-2) else threshold+1 end;
   n:=case when choice=z and payload=state and v>=threshold then 1 else 0 end;
   if n=1 then tp:=tp+1;end if;
   a:=a||chr(10)||format('%s,%s,%s,%s,%s',id,choice,payload,v,n);
  end loop;
  files:=jsonb_build_object('/evidence/labeled-events.csv',a,'/evidence/dsl.txt','Napisz regułę w symulowanym DSL: ZONE=strefa AND SEVERITY=poziom AND COUNT>=liczba. Strefy EDGE,CORE,ARCH; poziomy INFO,WARN,ERROR. Dopasowanie wymaga wszystkich trzech warunków. Wybierz jedyną regułę zgodną ze wszystkimi etykietami expected (1=alarm). Raport STREFA|POZIOM|PROG.');
  b:='event,zone,severity,count';
  for i in 1..20 loop
   choice:=case when i%3=0 then groups[1+(array_position(groups,z)%3)] else z end;
   payload:=case when i%4=0 then 'INFO' else state end;
   v:=threshold-2+(get_byte(h,i)%6);
   id:='RUN-'||tag||'-'||lpad(i::text,2,'0');
   if choice=z and payload=state and v>=threshold then ids:=array_append(ids,id);end if;
   b:=b||chr(10)||format('%s,%s,%s,%s',id,choice,payload,v);
  end loop;
  nextfiles:=jsonb_build_object('/evidence/live-events.csv',b,'/evidence/run.txt','Wykonaj zatwierdzoną regułę na nowym strumieniu. Raport LICZBA_ALARMOW|ID_ALARMOW w kolejności ID rozdzielonych |. Jeśli brak, wpisz 0|BRAK.');
  c:='id,zone,severity,count,expected';
  for i in 1..16 loop
   choice:=case when i%3=0 then groups[1+(array_position(groups,z)%3)] else z end;
   payload:=case when i%4=0 then 'INFO' else state end;
   v:=threshold-2+(get_byte(h,i+10)%6);
   n:=case when choice=z and payload=state and v>=threshold then 1 else 0 end;
   k:=n;if (i=5 and get_byte(h,7)%2=1) or (i=9 and get_byte(h,8)%2=1) then k:=1-n;end if;
   if n=1 and k=0 then fp:=fp+1;elsif n=0 and k=1 then fn:=fn+1;end if;
   c:=c||chr(10)||format('BLIND-%s-%s,%s,%s,%s,%s',tag,lpad(i::text,2,'0'),choice,payload,v,k);
  end loop;
  decision:=case when fp<=1 and fn=0 then 'DEPLOY' else 'TUNE' end;
  finalfiles:=jsonb_build_object('/evidence/blind-events.csv',c,'/evidence/monitor-policy.txt','Nie dostrajaj reguły na próbie niezależnej. Maksymalnie 1 FP i zero FN. Raport FP|FN|DEPLOY albo TUNE.');
  ans:=array[concat_ws('|',z,state,threshold),cardinality(ids)||'|'||coalesce(nullif(array_to_string(ids,'|'),''),'BRAK'),concat_ws('|',fp,fn,decision)];
 elsif m=52 then
  a:='workstation,writeblock,network,tool_verified,capacity'; limitv:=20+d;
  for i in 1..8 loop
   id:='WS-'||tag||'-'||lpad(i::text,2,'0');
   j:=1+(get_byte(h,1)%8);
   if i=j then wsid:=id;a:=a||chr(10)||format('%s,YES,ISOLATED,YES,%s',id,limitv+8);
   else k:=1+(i%4);a:=a||chr(10)||format('%s,%s,%s,%s,%s',id,case when k=1 then 'NO' else 'YES' end,case when k=2 then 'CONNECTED' else 'ISOLATED' end,case when k=3 then 'NO' else 'YES' end,case when k=4 then limitv-1 else limitv+10 end);end if;
  end loop;
  files:=jsonb_build_object('/evidence/workstations.csv',a,'/evidence/acquisition-policy.txt',format('Wybierz jedną stację do pozyskania obrazu: writeblock=YES, network=ISOLATED, tool_verified=YES, capacity >= %s GiB. Raport ID_STACJI.',limitv));
  sourceid:='IMG-'||tag;payload:='GENESIS SYNTHETIC IMAGE / '||sourceid||' / '||encode(h,'hex');digest:=encode(sha256(convert_to(payload,'UTF8')),'hex');
  b:='copy,source,mode,receipt';nextfiles:=jsonb_build_object('/evidence/manifest.txt','SOURCE='||sourceid||chr(10)||'SHA256='||digest,'/evidence/copy-policy.txt','Oryginał nie jest dostępny do modyfikacji. Wybierz kopię o zgodnym SHA-256, mode=RO i receipt=SIGNED. Oblicz skrót poleceniem sha256sum. Raport ID_KOPII|SHA256.');
  for i in 1..6 loop
   id:='COPY-'||tag||'-'||lpad(i::text,2,'0');j:=1+get_byte(h,2)%6;
   if i=j then validid:=id;state:='RO';choice:='SIGNED';a:=payload;
   else k:=1+(i%3);state:=case when k=1 then 'RW' else 'RO' end;choice:=case when k=2 then 'MISSING' else 'SIGNED' end;a:=case when k=3 then payload||' MODIFIED' else payload end;end if;
   b:=b||chr(10)||format('%s,%s,%s,%s',id,sourceid,state,choice);
   nextfiles:=nextfiles||jsonb_build_object('/evidence/'||id||'.img',a);
  end loop;
  nextfiles:=nextfiles||jsonb_build_object('/evidence/copies.csv',b);
  c:='transfer,copy,sequence,from_role,to_role,receipt';
  for i in 1..5 loop
   state:=case when i=2+get_byte(h,3)%3 and get_byte(h,4)%2=1 then 'MISSING' else 'SIGNED' end;
   if state='MISSING' then bad:=bad+1;end if;
   id:='TR-'||tag||'-'||lpad(i::text,2,'0');
   c:=c||chr(10)||format('%s,%s,%s,R%s,R%s,%s',id,validid,i,i,i+1,state);
  end loop;
  decision:=case when bad=0 then 'PRESERVE' else 'QUARANTINE' end;
  finalfiles:=jsonb_build_object('/evidence/transfers.csv',c,'/evidence/custody-policy.txt','Sprawdź podpisy pięciu kolejnych przekazań. Brak podpisu wymaga kwarantanny dowodu, nie usunięcia. Raport ID_KOPII|LICZBA_BRAKUJACYCH|PRESERVE albo QUARANTINE.');
  ans:=array[wsid,validid||'|'||digest,concat_ws('|',validid,bad,decision)];
 else raise exception 'Unsupported trust lab';end if;
 return jsonb_build_object('files',files,'stage2',nextfiles,'stage3',finalfiles,'answers',ans,'review','Porównaj politykę z dowodami, zachowaj niezależność prób. Raporty: '||array_to_string(ans,' → '));
end $$;
revoke all on function agc_ctf_private.console_case_final(integer,text) from public,anon,authenticated;
do $migration$
declare patch record; target regprocedure; def text;
begin
 for patch in select * from(values
 ('console_case','if m between 47 and 49 then','if m between 50 and 52 then return agc_ctf_private.console_case_final(m,secret);end if; if m between 47 and 49 then'),
 ('shadow_case','m between 44 and 49','m between 44 and 52'),
 ('agc_ctf','between 13 and 49','between 13 and 52'),('agc_ctf','between 26 and 49','between 26 and 52'),
 ('agc_ctf_help','between 26 and 49','between 26 and 52'),
 ('agc_ctf_help','case p_mission when 47',$h$case p_mission when 50 then (array['Filtruj risk>=8 i mandatory=YES.','Dopasuj test do konkretnego wymagania.','Niezależność, pełne pokrycie i koszt są obowiązkowe.','Zlicz FAIL i MISSING osobno.'])[lvl] when 51 then (array['Porównaj przykłady pozytywne i negatywne.','Zmieniaj jeden parametr reguły naraz.','Uruchom regułę na nowym strumieniu i zapisz ID.','Zlicz FP i FN względem etykiet próby.'])[lvl] when 52 then (array['Porównaj cztery wymagania stanowiska.','Odczytaj manifest i listę kopii.','Oblicz SHA-256, sprawdź RO i podpis.','Brak podpisu wymaga kwarantanny, nie usunięcia.'])[lvl] when 47$h$),
 ('agc_ctf_operation_stage','between 13 and 49','between 13 and 52'),('agc_ctf_operation_stage','46,47,48,49 then','46,47,48,49,50,51,52 then'),('agc_ctf_operation_stage','between 44 and 49','between 44 and 52'),
 ('agc_ctf_stage_catalog','between 2 and 49','between 2 and 52'),('agc_ctf_foundation_report','between 1 and 49','between 1 and 52'),('record_assessment_stage','between 1 and 49','between 1 and 52')
 )v(fn,old,new) loop
 select oid::regprocedure into strict target from pg_proc where pronamespace='agc_ctf_private'::regnamespace and proname=patch.fn;
 def:=pg_get_functiondef(target);if strpos(def,patch.old)=0 then raise exception 'Unexpected implementation %: %',target,patch.old;end if;execute replace(def,patch.old,patch.new);
 end loop;
end $migration$;
insert into agc_ctf_private.operation_catalog(mission,title,difficulty,ready) values (50,'Assurance Matrix',8,true),(51,'Script Sentinel',8,true),(52,'Evidence Foundry',8,true);
insert into agc_ctf_private.nice_statement_220 values ('T1328','Verify implementation of software, network, and system cybersecurity postures'),('S0655','Skill in designing secure test plans'),('K1215','Knowledge of security testing tools and techniques'),('T1387','Validate intrusion detection system alerts'),('S0650','Skill in writing scripts'),('K1125','Knowledge of continuous monitoring tools and techniques'),('T1051','Set up a forensic workstation'),('S0757','Skill in verifying the integrity of files'),('K0802','Knowledge of chain of custody policies and procedures') on conflict do nothing;
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values
 (50,1,'nice','K1215','risk-scope',1,10,8),(50,2,'nice','S0655','independent-test-plan',1,10,8),(50,3,'nice','T1328','acceptance-evidence',1,10,8),(50,3,'ecsf','tasks:Execute the audit plan and collect evidence and measurements','assurance-verdict',1,10,8),
 (51,1,'nice','K1125','monitoring-calibration',1,10,8),(51,2,'nice','S0650','constrained-rule-dsl',1,10,8),(51,3,'nice','T1387','blind-alert-validation',1,10,8),(51,3,'ecsf','tasks:Measure cybersecurity incidents detection and response effectiveness','monitoring-verdict',1,10,8),
 (52,1,'nice','T1051','workstation-selection',1,10,8),(52,2,'nice','S0757','hash-verification',1,10,8),(52,3,'nice','K0802','custody-review',1,10,8),(52,3,'ecsf','tasks:Preserve and protect digital evidence and make it available to authorised stakeholders','custody-verdict',1,10,8);
