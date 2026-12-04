create function agc_ctf_private.pulse_trial(secret text) returns jsonb language plpgsql immutable strict set search_path='' as $$
declare h bytea:=sha256(convert_to(secret||':pulse','UTF8')); phase int:=1+get_byte(h,0)%3; a int:=4+phase; b int:=16+phase;
 shift int:=get_byte(h,1)%2; key1 text:='A'||get_byte(h,2);key2 text:='B'||get_byte(h,3);spec jsonb; supp text;ans text[];
begin
 spec:=jsonb_build_object('events',jsonb_build_array(jsonb_build_array(key2,b),jsonb_build_array(key1,a)),
 'choices',jsonb_build_array(jsonb_build_array(key2,'BRAK',key1),jsonb_build_array('I2','I4','I8','F0','F1','F2','F3'),jsonb_build_array('DOPUSC','PRZEPROJEKTUJ')));
 supp:=format('Niezależna powtórka przy zatwierdzonym harmonogramie: rejestr referencyjny wykazał jednosekundowe zaniki w sekundach %s oraz %s. Wymóg: obydwa muszą być wykryte również w powtórce.',a,b+shift);
 ans:=array[key1||'|'||key2,'I4|F'||phase,case when shift=0 then 'DOPUSC' else 'PRZEPROJEKTUJ' end];
 return jsonb_build_object('files',jsonb_build_object('/evidence/field.json',spec::text,'/evidence/protokol.txt','Okno 0–23 s. Stan bazowy: interwał 4 s, faza 0. Zanik trwa tylko we wskazanej sekundzie. Ćwiczenie wymaga co najmniej jednego pomiaru na każde cztery sekundy i maksymalnie sześciu próbek na okno. Przetestuj harmonogram, który wykryje oba zaniki.'),
 'answers',ans,'supplement',supp,'review','Porównuj niezależny zapis referencyjny z momentami próbkowania. Sukces dla jednego przebiegu może zależeć od fazy. Próba na osobnym przebiegu sprawdza powtarzalność. '||array_to_string(ans,' → '));
end $$;
revoke all on function agc_ctf_private.pulse_trial(text) from public,anon,authenticated;
do $migration$
declare patch record; target regprocedure; def text;
begin
 for patch in select * from(values
 ('shadow_case','if m in (41,42)','if m=43 then return agc_ctf_private.pulse_trial(secret);end if; if m in (41,42)'),
 ('agc_ctf','between 13 and 42','between 13 and 43'),('agc_ctf','between 26 and 42','between 26 and 43'),
 ('agc_ctf_help','between 26 and 42','between 26 and 43'),
 ('agc_ctf_help','case p_mission when 41',$h$case p_mission when 43 then (array['Odtwórz pomiar bazowy.','Sprawdź chwile pomiarów względem odniesienia.','Policz koszt każdego wariantu.','Porównaj oba czasy powtórki z próbkami.'])[lvl] when 41$h$),
 ('agc_ctf_operation_stage','between 13 and 42','between 13 and 43'),
 ('agc_ctf_operation_stage','when 26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42 then','when 26,27,28,29,30,31,32,33,34,35,36,37,38,39,40,41,42,43 then'),
 ('agc_ctf_operation_stage','case when p_mission in (41,42) and s>=1','case when p_mission=43 and s>=1 then agc_ctf_private.pulse_trial(r.secret)->>''supplement'' when p_mission in (41,42) and s>=1'),
 ('agc_ctf_stage_catalog','between 2 and 42','between 2 and 43'),('agc_ctf_foundation_report','between 1 and 42','between 1 and 43'),('record_assessment_stage','between 1 and 42','between 1 and 43')
 )v(fn,old,new) loop
 select oid::regprocedure into strict target from pg_proc where pronamespace='agc_ctf_private'::regnamespace and proname=patch.fn;
 def:=pg_get_functiondef(target);if strpos(def,patch.old)=0 then raise exception 'Unexpected implementation %',target;end if;
 execute replace(def,patch.old,patch.new);
 end loop;
end $migration$;
insert into agc_ctf_private.operation_catalog(mission,title,difficulty,ready) values(43,'Pulse Window',6,true);
insert into agc_ctf_private.nice_statement_220 values ('T1093','Conduct interactive training exercises') on conflict do nothing;
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values(43,2,'nice','T1093','sampling-trial',1,10,6);
insert into agc_ctf_private.nice_statement_220 values ('T1954','Perform continuous monitoring') on conflict do nothing;
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values(43,1,'nice','T1954','sampling-trial',1,10,6);
insert into agc_ctf_private.nice_statement_220 values ('S0530','Skill in conducting research') on conflict do nothing;
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values(43,3,'nice','S0530','sampling-trial',1,10,6);
insert into agc_ctf_private.nice_statement_220 values ('K1071','Knowledge of continuous monitoring processes') on conflict do nothing;
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values(43,2,'nice','K1071','sampling-trial',1,10,6);
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values(43,3,'ecsf','knowledge:Cybersecurity-related research, development and innovation (RDI)','sampling-trial',1,10,6);
