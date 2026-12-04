create function agc_ctf_private.shadow_field(m integer, secret text)
returns jsonb language plpgsql immutable strict set search_path='' as $$
declare seed bytea:=sha256(convert_to(secret||':field:'||m,'UTF8')); ids text[]; extra boolean:=get_byte(seed,1)%2=0;
 target text:=case when get_byte(seed,2)%2=0 then 'DF' else 'IR' end; alternate text:=case target when 'DF' then 'IR' else 'DF' end;
 items jsonb; spec jsonb; files jsonb; supp text; ans text[]; review text; slots jsonb; busy text; a text; b text; port int:=case when get_byte(seed,4)%2=0 then 443 else 6514 end;
begin
 select array_agg('K'||lpad(n::text,2,'0') order by md5(secret||n)) into ids from generate_series(1,8)n;
 if m=39 then
 items:=jsonb_build_array(jsonb_build_array(ids[1],'Próba bazowa','START','BASE',1),jsonb_build_array(ids[2],'Dyżur mentorski','BASE',target,2),jsonb_build_array(ids[3],'Samodzielna próba',target,'LEAD',1),jsonb_build_array(ids[4],'Staże równoległe','BASE',alternate,1),jsonb_build_array(ids[5],'Kurs przyspieszony','BASE',target,4),jsonb_build_array(ids[6],'Bezpośrednia obserwacja',alternate,'OBS',1));
 slots:=jsonb_build_array(ids[1],ids[2],ids[3],ids[4],ids[5],ids[6]);
 supp:=case when extra then 'Mentor traci drugi tydzień swojego dwutygodniowego dyżuru. Zastępca może przejąć tylko obserwację. Termin pozostaje bez zmian.' else 'Mentor potwierdza pełne dwa tygodnie dyżuru. Termin pozostaje bez zmian.' end;
 spec:=jsonb_build_object('items',items,'target',target,'choices',jsonb_build_array(slots,jsonb_build_array('BASE',target,alternate,'OBS','LEAD'),jsonb_build_array('UTRZYMAJ','PRZEPLANUJ')));
 files:=jsonb_build_object('/evidence/kontrakt.txt',format('Zbuduj ścieżkę od START do LEAD w czterech tygodniach. Każdy moduł kończy się przed rozpoczęciem następnego. Dyżur ma dotyczyć specjalizacji %s. Wypisz po kolei trzy moduły, następnie kwalifikacje wymagane na wejściu do dyżuru i samodzielnej próby. Bez pełnego dyżuru nie można zatwierdzić terminu.',target));
 ans:=array[ids[1]||'|'||ids[2]||'|'||ids[3],'BASE|'||target,case when extra then 'PRZEPLANUJ' else 'UTRZYMAJ' end];
 review:='Krótszy staż w innej specjalizacji nie otwiera samodzielnej próby. Kurs przyspieszony zajmuje cały budżet czasu bez próby bazowej i końcowej. Obserwacja nie zastępuje wymaganego dyżuru.';
 elsif m=40 then
 a:=ids[1];b:=ids[2];busy:=case when extra then 'BRAK' else 'ACK' end;
 items:=jsonb_build_array(jsonb_build_array('EDGE',a,'główny',port),jsonb_build_array('EDGE',b,'rezerwowy',port),jsonb_build_array(a,'VAULT','główny',port),jsonb_build_array(b,'VAULT','rezerwowy',case port when 443 then 6514 else 443 end),jsonb_build_array(b,'MON','diagnostyka',port));
 spec:=jsonb_build_object('items',items,'target',port,'choices',jsonb_build_array(jsonb_build_array('EDGE',a,b,'VAULT','MON'),jsonb_build_array(a,b,'VAULT','MON','443','6514'),jsonb_build_array('PRZYWROC','WSTRZYMAJ')));
 files:=jsonb_build_object('/evidence/kontrakt.txt',format('Zrekonstruuj zapasowy tor od EDGE do VAULT i sprawdź każdy odcinek sondą na wymaganym porcie TCP %s. MON to odrębna usługa. Wskaż niesprawny odcinek (początek, koniec, wymagany port). Po korekcie dopuść przełączenie tylko gdy VAULT potwierdzi zapis rekordów, a nie samo zestawienie TCP.',port));
 supp:=format('Po korekcie: TCP %s = UP; MON = ACK; VAULT — potwierdzenie trwałego zapisu: %s.',port,busy);
 ans:=array['EDGE|'||b||'|VAULT',b||'|VAULT|'||port,case when extra then 'WSTRZYMAJ' else 'PRZYWROC' end];
 review:='Należy rozdzielić łączność na wejściu, właściwy port na wyjściu i potwierdzenie aplikacyjne VAULT. Działający MON nie dowodzi, że archiwum utrwaliło rekordy.';
 else raise exception 'Nieobsługiwana operacja';end if;
 select jsonb_agg(v order by md5(secret||v::text)) into items from jsonb_array_elements(items)v;
 select jsonb_agg((select jsonb_agg(x order by md5(secret||x::text)) from jsonb_array_elements(v)x) order by n) into slots from jsonb_array_elements(spec->'choices') with ordinality t(v,n);
 spec:=spec||jsonb_build_object('items',items,'choices',slots);
 return jsonb_build_object('files',files||jsonb_build_object('/evidence/field.json',spec::text),'answers',ans,'supplement',supp,'review',review||chr(10)||supp||chr(10)||array_to_string(ans,' → '));
end $$;
revoke all on function agc_ctf_private.shadow_field(integer,text) from public,anon,authenticated;
do $migration$
declare patch record; target regprocedure; def text;
begin
 for patch in select * from(values
 ('shadow_case','if m in (37,38)','if m in (39,40) then return agc_ctf_private.shadow_field(m,secret);end if; if m in (37,38)'),
 ('agc_ctf','between 13 and 38','between 13 and 40'),('agc_ctf','between 26 and 38','between 26 and 40'),
 ('agc_ctf_help','between 26 and 38','between 26 and 40'),
 ('agc_ctf_help','case p_mission when 37', $hint$case p_mission when 39 then (array['Rozpocznij od jedynego modułu dla START.','Śledź zależności kwalifikacji.','Sprawdź koszt czasu krótszej alternatywy i poziom końcowy.','Brak pełnego dyżuru wymaga zmiany planu.'])[lvl] when 40 then (array['Rozpocznij sondowanie od EDGE.','Śledź wyłącznie tor rezerwowy do VAULT.','Porównaj odpowiedzi na obu portach tego samego odcinka.','Do przywrócenia konieczne jest potwierdzenie archiwum.'])[lvl] when 37$hint$),
 ('agc_ctf_operation_stage','between 13 and 38','between 13 and 40'),
 ('agc_ctf_operation_stage','when 26,27,28,29,30,31,32,33,34,35,36,37,38 then','when 26,27,28,29,30,31,32,33,34,35,36,37,38,39,40 then'),
 ('agc_ctf_operation_stage','case when p_mission in (37,38) and s>=1','case when p_mission in (39,40) and s>=1 then agc_ctf_private.shadow_field(p_mission,r.secret)->>''supplement'' when p_mission in (37,38) and s>=1'),
 ('agc_ctf_stage_catalog','between 2 and 38','between 2 and 40'),('agc_ctf_foundation_report','between 1 and 38','between 1 and 40'),('record_assessment_stage','between 1 and 38','between 1 and 40')
 )v(fn,old,new) loop
 select oid::regprocedure into strict target from pg_proc where pronamespace='agc_ctf_private'::regnamespace and proname=patch.fn;
 def:=pg_get_functiondef(target);if strpos(def,patch.old)=0 then raise exception 'Unexpected implementation %',target;end if;
 execute replace(def,patch.old,patch.new);
 end loop;
end $migration$;
insert into agc_ctf_private.operation_catalog(mission,title,difficulty,ready) values(39,'Shift Architect',5,true),(40,'Echo Circuit',6,true);
insert into agc_ctf_private.nice_statement_220(id,statement) values ('T1468','Establish organizational cybersecurity career pathways'),('T1478','Determine cybersecurity career field qualification requirements'),('S0410','Skill in creating career path definitions'),('K0648','Knowledge of career paths') on conflict(id) do nothing;
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (39,1,'nice','T1468','career-scheduling',1,10,5);
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (39,2,'nice','T1478','career-scheduling',1,10,5);
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (39,1,'nice','S0410','career-scheduling',1,10,5);
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (39,2,'nice','K0648','career-scheduling',1,10,5);
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (39,3,'ecsf','skills:Establish a cybersecurity plan','career-scheduling',1,10,5);
insert into agc_ctf_private.nice_statement_220(id,statement) values ('T1424','Evaluate network infrastructure vulnerabilities'),('T1112','Validate network alerts'),('S0490','Skill in recreating network topologies'),('K0861','Knowledge of network port capabilities and applications') on conflict(id) do nothing;
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (40,2,'nice','T1424','path-probing',1,10,6);
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (40,3,'nice','T1112','path-probing',1,10,6);
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (40,1,'nice','S0490','path-probing',1,10,6);
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (40,2,'nice','K0861','path-probing',1,10,6);
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (40,3,'ecsf','tasks:Evaluate the resilience of the cybersecurity controls and mitigation actions taken after a cybersecurity or data breach incident','path-probing',1,10,6);
