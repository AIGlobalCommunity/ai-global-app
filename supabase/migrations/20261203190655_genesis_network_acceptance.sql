create function agc_ctf_private.network_acceptance(m integer, secret text)
returns jsonb language plpgsql immutable strict set search_path='' as $$
declare seed bytea:=sha256(convert_to(secret||':accept:'||m,'UTF8')); tag text:=upper(substr(encode(seed,'hex'),1,5));
 a text:='P'||(1+get_byte(seed,1)%12); b text:='P'||(13+get_byte(seed,2)%12);
 baseline int:=100+get_byte(seed,3); loss int:=2+get_byte(seed,4)%12;
 rx int:=97+get_byte(seed,5)%4; observed int:=97+get_byte(seed,6)%4;
 expected int:=100+get_byte(seed,7); prod text:='SW-'||tag;
 files jsonb; supplement text; answers text[]; explanation text; choice text;
begin
 if get_byte(seed,8)%2=1 then select b,a into a,b;end if;
 if m=31 then
  files:=jsonb_build_object('/evidence/zlecenie.txt',format('Przetestuj %s po aktualizacji sterownika. Zmierz przyrost CRC w 60 sekund. Wskaż port z największym przyrostem. Po jego identyfikacji otrzymasz pomiar niezależnego odbiornika. Warunek odbioru: maksymalnie 1 utracony pakiet na 100.',prod),
   '/evidence/start.csv',format(E'port,CRC\n%s,%s\n%s,%s',a,baseline,b,baseline+90),
   '/evidence/koniec.csv',format(E'port,CRC\n%s,%s\n%s,%s',b,baseline+91,a,baseline+loss));
  supplement:=format('Odbiornik sprzętowy dla %s: wysłano 100 pakietów, odebrano %s. W konsoli sterownika wysłanie potwierdzono dla wszystkich 100.',a,rx);
  choice:=case when rx>=99 then 'ODBIERZ' else 'WSTRZYMAJ' end;
  answers:=array[a||'|'||loss,'100|'||rx||'|'||(100-rx),prod||'|'||a||'|'||choice];
  explanation:=format('Przyrost CRC na %s wynosi %s, na %s wynosi 1. Sam licznik narastający myli port z dłuższą historią z portem degradującym się w czasie próby. Niezależny odbiornik zarejestrował %s/100. Ubytek %s oznacza decyzję %s.',a,loss,b,rx,100-rx,choice);
 elsif m=32 then
  files:=jsonb_build_object('/evidence/polityka.txt',format('Przywróć kontrolę ruchu do archiwum. Zatwierdzona kolejność: %s → SENSOR → ARCH. Trasa awaryjna musi również przechodzić przez SENSOR. Wybierz profil spełniający obydwa warunki. Przy odbiorze wszystkie zdarzenia nadane muszą wystąpić w pomiarze archiwum.',prod),
   '/evidence/trasy.csv',format(E'profil,główny,awaryjny\n%s,SENSOR+ARCH,SENSOR+ARCH\n%s,SENSOR+ARCH,ARCH',a,b),
   '/evidence/zmiana.csv',format(E'sprzęt,profil_aktywny,cel\n%s,%s,ARCH\nLAB,%s,TEST',prod,b,a));
  supplement:=format('Próba przełączenia po zmianie profilu. Nadano %s zdarzeń. SENSOR zarejestrował %s, ARCH potwierdził %s. Wszystkie odczyty obejmują identyczne okno.',expected,expected,expected-(100-observed));
  choice:=case when observed=100 then 'ZATWIERDZ' else 'COFNIJ' end;
  answers:=array[b||'|'||a,expected||'|'||(expected-(100-observed))||'|'||(100-observed),prod||'|'||a||'|'||choice];
  explanation:=format('W profilu %s ścieżka zapasowa pomija SENSOR. Profil %s obejmuje oba tory kontrolą. Z %s testowych zdarzeń do archiwum nie dotarło %s. Pełne pokrycie wymaga zerowego ubytku. Decyzja dla urządzenia %s: %s.',b,a,expected,100-observed,prod,choice);
 else raise exception 'Nieobsługiwana operacja';end if;
 return jsonb_build_object('files',files,'supplement',supplement,'answers',answers,'review',explanation||chr(10)||supplement||chr(10)||array_to_string(answers,' → '));
end $$;
revoke all on function agc_ctf_private.network_acceptance(integer,text) from public,anon,authenticated;

do $migration$
declare patch record; target regprocedure; def text;
begin
 for patch in select * from(values
 ('shadow_case','if m in (29,30)','if m in (31,32) then return agc_ctf_private.network_acceptance(m,secret);end if; if m in (29,30)'),
 ('agc_ctf','between 13 and 30','between 13 and 32'),('agc_ctf','between 26 and 30','between 26 and 32'),
 ('agc_ctf_help','between 26 and 30','between 26 and 32'),
 ('agc_ctf_help','case p_mission when 29', $hint$case p_mission when 31 then (array['Porównuj te same porty według identyfikatora.','Odejmij wartości startowe od końcowych.','Porównaj licznik wysłanych z odczytem odbiornika.','W raporcie połącz urządzenie, port i decyzję według dopuszczalnej straty.'])[lvl] when 32 then (array['Sprawdź sprzęt produkcyjny w rejestrze zmiany.','Porównaj obie trasy każdego profilu z polityką.','Odejmij potwierdzenia ARCH od liczby zdarzeń nadanych.','Zatwierdzenie wymaga pełnej zgodności obu liczników.'])[lvl] when 29$hint$),
 ('agc_ctf_operation_stage','between 13 and 30','between 13 and 32'),
 ('agc_ctf_operation_stage','when 26,27,28,29,30 then','when 26,27,28,29,30,31,32 then'),
 ('agc_ctf_operation_stage','return jsonb_build_object(''retest''','return jsonb_build_object(''supplement'',case when p_mission in (31,32) and s>=1 then agc_ctf_private.network_acceptance(p_mission,r.secret)->>''supplement'' end,''retest'''),
 ('agc_ctf_stage_catalog','between 2 and 30','between 2 and 32'),('agc_ctf_foundation_report','between 1 and 30','between 1 and 32'),('record_assessment_stage','between 1 and 30','between 1 and 32')
 )v(fn,old,new) loop
 select oid::regprocedure into strict target from pg_proc where pronamespace='agc_ctf_private'::regnamespace and proname=patch.fn;
 def:=pg_get_functiondef(target);if strpos(def,patch.old)=0 then raise exception 'Unexpected implementation %',target;end if;
 execute replace(def,patch.old,patch.new);
 end loop;
end $migration$;
insert into agc_ctf_private.operation_catalog(mission,title,difficulty,ready) values(31,'Signal Margin',7,true),(32,'Failover Trace',8,true);
insert into agc_ctf_private.nice_statement_220(id,statement) values ('T1313','Test network infrastructure, including software and hardware devices'),('T0153','Monitor network capacity and performance'),('S0421','Skill in operating network equipment'),('K0936','Knowledge of network hardware threats and vulnerabilities') on conflict(id) do nothing;
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (31,3,'nice','T1313','crc-acceptance',1,10,7),(31,2,'nice','T0153','crc-acceptance',1,10,7),(31,1,'nice','S0421','crc-acceptance',1,10,7),(31,1,'nice','K0936','crc-acceptance',1,10,7),(31,3,'ecsf','knowledge:Offensive and defensive security practices','crc-acceptance',1,10,7);
insert into agc_ctf_private.nice_statement_220(id,statement) values ('T1314','Maintain network infrastructure, including software and hardware devices'),('T1050','Improve network security practices'),('S0523','Skill in constructing networks'),('K1000','Knowledge of evasion principles and practices') on conflict(id) do nothing;
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (32,3,'nice','T1314','failover-assurance',1,10,8),(32,2,'nice','T1050','failover-assurance',1,10,8),(32,1,'nice','S0523','failover-assurance',1,10,8),(32,1,'nice','K1000','failover-assurance',1,10,8),(32,3,'ecsf','skills:Analyse business processes, assess and review software or hardware security, as well as technical and organisational controls','failover-assurance',1,10,8);
