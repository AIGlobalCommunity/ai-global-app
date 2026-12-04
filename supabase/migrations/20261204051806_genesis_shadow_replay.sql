create function agc_ctf_private.shadow_replay(m integer, secret text)
returns jsonb language plpgsql immutable strict set search_path='' as $$
declare seed bytea:=sha256(convert_to(secret||':replay:'||m,'UTF8')); ids text[]; base int:=200+get_byte(seed,2);
 kind text:=case when get_byte(seed,3)%2=0 then 'DNS' else 'HTTP' end; other text:=case kind when 'DNS' then 'HTTP' else 'DNS' end;
 zone text:=case when get_byte(seed,4)%2=0 then 'LAB' else 'EDGE' end; alt text:=case zone when 'LAB' then 'EDGE' else 'LAB' end;
 ok boolean:=get_byte(seed,5)%2=0; samples jsonb; spec jsonb; files jsonb; supp text; ans text[]; review text;
 n int:=2+get_byte(seed,6)%3; grp text:=case when get_byte(seed,7)%2=0 then 'NOC' else 'DZIEN' end; peer text:=case grp when 'NOC' then 'DZIEN' else 'NOC' end;
begin
 select array_agg('E'||n0 order by md5(secret||n0)) into ids from generate_series(1,8)n0;
 if m=41 then
 samples:=jsonb_build_array(jsonb_build_array(ids[1],base,'IAM','LOGIN',zone,'C7'),jsonb_build_array(ids[2],base+3,kind,'BURST',zone,'C7'),jsonb_build_array(ids[3],base+8,'DLP','EXPORT',zone,'C7'),jsonb_build_array(ids[4],base+2,kind,'BURST',alt,'B2'),jsonb_build_array(ids[5],base+4,other,'BURST',zone,'A4'));
 files:=jsonb_build_object('/evidence/mandat.txt','Identyfikator sesji incydentu to C7. Odtwórz logowanie, anomalię i eksport w kolejności czasu. Zbuduj sygnaturę anomalii BURST o zerowych fałszywych alarmach (protokół i strefa); sprawdź różnicę między filtrowaniem jednym a dwoma polami. Przy odbiorze nowego sensora wymagamy wykrycia wszystkich 10 zdarzeń kontrolnych bez fałszywych alarmów.');
 spec:=jsonb_build_object('choices',jsonb_build_array((select jsonb_agg(x order by x) from unnest(ids[1:5])x),jsonb_build_array('DNS','HTTP','LAB','EDGE'),jsonb_build_array('WDROZ','DOSTROJ')));
 supp:=format('Próba nowego punktu obserwacji: zdarzenia referencyjne 10; wykryte poprawnie %s; fałszywe alarmy 0.',case when ok then 10 else 9 end);
 ans:=array[ids[1]||'|'||ids[2]||'|'||ids[3],kind||'|'||zone,case when ok then 'WDROZ' else 'DOSTROJ' end];
 review:='Powiąż zegar z sesją C7. Sam protokół obejmuje ruch z innej strefy, a sama strefa obejmuje inny protokół. Odbiór sensora wymaga również kontroli przeoczeń.';
 elsif m=42 then
 select jsonb_agg(jsonb_build_array('P'||i,case when i<=8 then grp else peer end,case when i<=4 or i between 9 and 12 then 'TAK' else 'NIE' end,case when i<=n or i between 9 and 12 then 'TAK' else 'NIE' end)) into samples from generate_series(1,16)i;
 -- For the target cohort at least one incident is missed.
 if n=4 then n:=3;samples:=jsonb_set(samples,'{3,3}','"NIE"');end if;
 files:=jsonb_build_object('/evidence/mandat.txt','Próba transferu szkolenia. Każda karta to niezależna decyzja operatora. Wskaż grupę o niższej czułości oraz liczbę FN i TP w tej grupie. Zaprojektuj interwencję wybierając trening skierowany na problem oraz metrykę potwierdzającą transfer. Kontrola wdrożeniowa: precision i recall muszą wynosić co najmniej 80% każde, na niezależnym powtórzeniu.');
 spec:=jsonb_build_object('choices',jsonb_build_array(jsonb_build_array('DZIEN','NOC','FN1','FN2','FN3','TP1','TP2','TP3','TP4'),jsonb_build_array('PRZEOCZENIA','NADMIAROWE-ALARMY','RECALL','FREKWENCJA'),jsonb_build_array('ROZSZERZ','POWTORZ')));
 supp:=format('Niezależna próba po treningu: TP=8, FP=%s, FN=2, TN=16. Wydaj decyzję dla obu progów 80%%.',case when ok then 2 else 3 end);
 ans:=array[grp||'|FN'||(4-n)||'|TP'||n,'PRZEOCZENIA|RECALL',case when ok then 'ROZSZERZ' else 'POWTORZ' end];
 review:='FN to incydent pominięty przez operatora. Trenuj rozpoznawanie przeoczeń; samo ograniczenie liczby alarmów może pogorszyć czułość. W powtórzeniu recall=8/10. Precision=TP/(TP+FP) należy ocenić osobno.';
 else raise exception 'Nieobsługiwana operacja';end if;
 select jsonb_agg(x order by md5(secret||x::text)) into samples from jsonb_array_elements(samples)x;
 return jsonb_build_object('files',files||jsonb_build_object('/evidence/field.json',(spec||jsonb_build_object('samples',samples))::text),'answers',ans,'supplement',supp,'review',review||chr(10)||supp||chr(10)||array_to_string(ans,' → '));
end $$;
revoke all on function agc_ctf_private.shadow_replay(integer,text) from public,anon,authenticated;
do $migration$
declare patch record; target regprocedure; def text;
begin
 for patch in select * from(values
 ('shadow_case','if m in (39,40)','if m in (41,42) then return agc_ctf_private.shadow_replay(m,secret);end if; if m in (39,40)'),
 ('agc_ctf','between 13 and 40','between 13 and 42'),('agc_ctf','between 26 and 40','between 26 and 42'),
 ('agc_ctf_help','between 26 and 40','between 26 and 42'),
 ('agc_ctf_help','case p_mission when 39', $hint$case p_mission when 41 then (array['Porównaj sesje w nagraniu.','Ułóż zdarzenia C7 według czasu.','Wykonaj próbę negatywną dla samego protokołu.','Sprawdź przeoczenia przy odbiorze.'])[lvl] when 42 then (array['Pogrupuj karty według zmiany.','Porównaj etykietę eksperta z alarmem operatora.','Przeoczenia obniżają recall.','Oblicz oddzielnie TP/(TP+FP) oraz TP/(TP+FN).'])[lvl] when 39$hint$),
 ('agc_ctf_operation_stage','between 13 and 40','between 13 and 42'),
 ('agc_ctf_operation_stage','when 26,27,28,29,30,31,32,33,34,35,36,37,38,39,40 then','when 26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42 then'),
 ('agc_ctf_operation_stage','case when p_mission in (39,40) and s>=1','case when p_mission in (41,42) and s>=1 then agc_ctf_private.shadow_replay(p_mission,r.secret)->>''supplement'' when p_mission in (39,40) and s>=1'),
 ('agc_ctf_stage_catalog','between 2 and 40','between 2 and 42'),('agc_ctf_foundation_report','between 1 and 40','between 1 and 42'),('record_assessment_stage','between 1 and 40','between 1 and 42')
 )v(fn,old,new) loop
 select oid::regprocedure into strict target from pg_proc where pronamespace='agc_ctf_private'::regnamespace and proname=patch.fn;
 def:=pg_get_functiondef(target);if strpos(def,patch.old)=0 then raise exception 'Unexpected implementation %',target;end if;
 execute replace(def,patch.old,patch.new);
 end loop;
end $migration$;
insert into agc_ctf_private.operation_catalog(mission,title,difficulty,ready) values(41,'Trace Loom',6,true),(42,'Mirror Trial',6,true);
insert into agc_ctf_private.nice_statement_220(id,statement) values ('T1425','Recommend network infrastructure enhancements'),('T1391','Reconstruct malicious attacks'),('S0566','Skill in developing signatures'),('K1089','Knowledge of protocol analyzer tools and techniques') on conflict(id) do nothing;
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (41,3,'nice','T1425','trace-replay',1,10,6);
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (41,1,'nice','T1391','trace-replay',1,10,6);
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (41,2,'nice','S0566','trace-replay',1,10,6);
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (41,1,'nice','K1089','trace-replay',1,10,6);
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (41,2,'ecsf','tasks:Select and apply frameworks, methods, standards, tools and protocols including a building and testing a proof of concept to support projects','trace-replay',1,10,6);
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (41,3,'ecsf','skills:Decompose and analyse systems to identify weaknesses and ineffective controls','trace-replay',1,10,6);
insert into agc_ctf_private.nice_statement_220(id,statement) values ('T0101','Evaluate the effectiveness and comprehensiveness of existing training programs'),('T1924','Determine effectiveness of security controls'),('S0381','Skill in developing training programs'),('K1335','Knowledge of recall and precision metrics for classification tasks') on conflict(id) do nothing;
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (42,1,'nice','T0101','transfer-audit',1,10,6);
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (42,3,'nice','T1924','transfer-audit',1,10,6);
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (42,2,'nice','S0381','transfer-audit',1,10,6);
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (42,3,'nice','K1335','transfer-audit',1,10,6);
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (42,3,'ecsf','tasks:Monitor, evaluate and report training effectiveness','transfer-audit',1,10,6);
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (42,1,'ecsf','skills:Identify needs in cybersecurity awareness, training and education','transfer-audit',1,10,6);
