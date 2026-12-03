create function agc_ctf_private.shadow_decision(m integer, secret text)
returns jsonb language plpgsql immutable strict set search_path='' as $$
declare seed bytea:=sha256(convert_to(secret||':decision:'||m,'UTF8'));
 codes text[]; i int; p int:=400+get_byte(seed,2); skew int:=11+get_byte(seed,3)%25;
 bytes int:=1000+get_byte(seed,4); gap int:=3+get_byte(seed,5)%11;
 clean boolean:=get_byte(seed,6)%2=0; addr text:='192.0.2.'||(10+get_byte(seed,7)%200);
 files jsonb; supp text; ans text[]; review text; actions text;
begin
 select array_agg('R'||lpad(n::text,2,'0') order by md5(secret||':'||n)) into codes from generate_series(1,12)n;
 if m=35 then
 files:=jsonb_build_object('/evidence/mandat.txt',format('Alarm dotyczy wysyłki do ARCH z %s. Czas przepływu pochodzi z sensora. Początek dzierżawy włącznie, koniec wyłącznie. Rekordy z dwóch sond o tym samym identyfikatorze segmentu opisują te same bajty. Odtwórz stan, wybierz izolowaną maszynę diagnostyczną z migawki incydentu: dysk tylko do odczytu i interfejs bez trasy do produkcji. Po izolacji zamknij incydent tylko przy pełnym pokryciu pomiaru i zerowym ruchu do ARCH.',addr),
 '/evidence/zegary.csv',format(E'źródło,sekunda_lokalna,sekunda_UTC\nSENSOR,%s,300\nDHCP,300,300',300+skew),
 '/evidence/dzierzawy.csv',format(E'IP,host,od_UTC,do_UTC\n%s,%s,%s,%s\n%s,%s,%s,%s',addr,codes[2],p+1,p+120,addr,codes[1],p-120,p+1),
 '/evidence/sondy.csv',format(E'sekunda_sensora,cel,segment,bajty,sonda\n%s,ARCH,%s,%s,A\n%s,BACKUP,%s,800,A\n%s,ARCH,%s,%s,B\n%s,ARCH,%s,%s,A',p+skew,codes[3],bytes,p+skew,codes[4],p+skew,codes[3],bytes,p+skew,codes[5],gap),
 '/evidence/obrazy.csv',format(E'ID,migawka,dysk,sieć\n%s,%s,RO,PROD\n%s,%s,RO,LAB\n%s,%s,RW,LAB\n%s,%s,RO,LAB',codes[6],codes[1],codes[7],codes[1],codes[8],codes[1],codes[9],codes[2]));
 supp:=format('Po izolacji oczekiwano %s sekund telemetrii. Sonda przekazała %s sekund. Zarejestrowano 0 bajtów do ARCH. Brakujące sekundy nie mają drugiego źródła.',p,p-case when clean then 0 else gap end);
 ans:=array[codes[1]||'|'||p||'|'||(bytes+gap),codes[7]||'|'||codes[6]||'|'||codes[8],(case when clean then 0 else gap end)||'|'||case when clean then 'ZAMKNIJ' else 'UZUPELNIJ' end];
 review:=format('Odejmij przesunięcie sensora %s s. W UTC %s adres należał do %s; użycie czasu surowego obciążyłoby kolejnego właściciela. Powtórzenie segmentu na sondzie B nie zwiększa transferu. Tylko obraz %s spełnia trzy warunki. Zerowy transfer przy luce pomiarowej nie wystarcza do zamknięcia.',skew,p,codes[1],codes[7]);
 elsif m=36 then
 files:=jsonb_build_object('/evidence/mandat.txt','Publikujesz mapę wiedzy dla operatora nocnego. Zbuduj łańcuch SYMPTOM > DECYZJA > WERYFIKACJA. Każdy materiał musi mieć aktualny podpis właściciela (OK), odpowiadać wydaniu produkcyjnemu i bazować na wybranym poprzedniku. Odrzuć kandydatów po stanie i po zależnościach. Próg odbioru to co najmniej 80% samodzielnych zaliczeń w KAŻDEJ grupie. Wyłącz powtórki wspomagane. Raportuj najniższy wynik i liczebność jego grupy.',
 '/evidence/wydanie.csv',format(E'środowisko,wydanie\nPROD,%s\nPILOT,%s',p,p+1),
 '/evidence/katalog.csv',format(E'id,typ,wydanie,podpis,bazuje_na\n%s,DECYZJA,%s,OK,%s\n%s,WERYFIKACJA,%s,OK,%s\n%s,SYMPTOM,%s,OK,-\n%s,DECYZJA,%s,COFNIETY,%s\n%s,SYMPTOM,%s,OK,-\n%s,WERYFIKACJA,%s,OK,%s\n%s,DECYZJA,%s,OK,%s',codes[4],p,codes[5],codes[6],p,codes[4],codes[1],p,codes[7],p,codes[1],codes[5],p+1,codes[3],p,codes[2],codes[2],p,codes[1]),
 '/evidence/aliasy.csv',format(E'etykieta,odsyłacz\nNOC-DECYZJA,%s\nNOC-TEST,%s\nNOC-START,%s',codes[4],codes[6],codes[1]));
 i:=case when clean then 8 else 7 end;
 supp:=format('Pilotaż nowej mapy: DZIEŃ samodzielnie %s/%s; NOC samodzielnie %s/10; NOC dodatkowe powtórki z instruktorem 4/4. Mianowniki oznaczają osoby w danej próbie.',p-gap,p,i);
 ans:=array[codes[1]||'|'||codes[2]||'|'||codes[3],codes[4]||'|'||codes[2]||'|'||codes[6]||'|'||codes[3],'NOC|'||(10*i)||'|10|'||case when clean then 'PUBLIKUJ' else 'WSTRZYMAJ' end];
 review:=format('Publikowane wydanie %s eliminuje początek pilota. Węzeł %s ma właściwy podpis i wydanie, lecz prowadzi do pilota. Jego potomek dziedziczy przerwaną ścieżkę. Napraw oba aliasy. Średnia ważona maskuje wynik grupy nocnej; powtórki z instruktorem nie potwierdzają samodzielności.',p,codes[4]);
 else raise exception 'Nieobsługiwana operacja'; end if;
 -- Preserve headers while permuting observations independently for each case.
 select jsonb_object_agg(key,case when key like '%.csv' then
   (select string_agg(row_text,chr(10) order by (ordinal=1) desc,md5(secret||key||row_text))
    from regexp_split_to_table(value,chr(10)) with ordinality as records(row_text,ordinal))
   else value end) into files from jsonb_each_text(files);
 return jsonb_build_object('files',files,'answers',ans,'supplement',supp,'review',review||chr(10)||supp||chr(10)||array_to_string(ans,' → '));
end $$;
revoke all on function agc_ctf_private.shadow_decision(integer,text) from public,anon,authenticated;
do $migration$
declare patch record; target regprocedure; def text;
begin
 for patch in select * from(values
 ('shadow_case','if m in (33,34)','if m in (35,36) then return agc_ctf_private.shadow_decision(m,secret);end if; if m in (33,34)'),
 ('agc_ctf','between 13 and 34','between 13 and 36'),('agc_ctf','between 26 and 34','between 26 and 36'),
 ('agc_ctf_help','between 26 and 34','between 26 and 36'),
 ('agc_ctf_help','case p_mission when 33', $hint$case p_mission when 35 then (array['Oblicz offset pary odczytów zegara.','Sprawdź dzierżawę w UTC i unikalne segmenty ARCH.','Wybierz RO i LAB dla migawki właściwego hosta.','Oceń kompletność telemetrii przed decyzją.'])[lvl] when 36 then (array['Ustal wydanie PROD.','Prześledź zależności aż do początku.','Napraw obie krawędzie mapy.','Porównuj wyniki samodzielne osobno w każdej grupie.'])[lvl] when 33$hint$),
 ('agc_ctf_operation_stage','between 13 and 34','between 13 and 36'),
 ('agc_ctf_operation_stage','when 26,27,28,29,30,31,32,33,34 then','when 26,27,28,29,30,31,32,33,34,35,36 then'),
 ('agc_ctf_operation_stage','case when p_mission in (33,34) and s>=1','case when p_mission in (35,36) and s>=1 then agc_ctf_private.shadow_decision(p_mission,r.secret)->>''supplement'' when p_mission in (33,34) and s>=1'),
 ('agc_ctf_stage_catalog','between 2 and 34','between 2 and 36'),('agc_ctf_foundation_report','between 1 and 34','between 1 and 36'),('record_assessment_stage','between 1 and 34','between 1 and 36')
 )v(fn,old,new) loop
 select oid::regprocedure into strict target from pg_proc where pronamespace='agc_ctf_private'::regnamespace and proname=patch.fn;
 def:=pg_get_functiondef(target);if strpos(def,patch.old)=0 then raise exception 'Unexpected implementation %',target;end if;
 execute replace(def,patch.old,patch.new);
 end loop;
end $migration$;
insert into agc_ctf_private.operation_catalog(mission,title,difficulty,ready) values(35,'Clock Divide',7,true),(36,'Broken Index',7,true);
insert into agc_ctf_private.nice_statement_220(id,statement) values ('T1323','Analyze network traffic associated with malicious activities'),('T1669','Analyze system vulnerabilities within a network'),('K0760','Knowledge of server diagnostic tools and techniques'),('K0761','Knowledge of Fault Detection and Diagnostics (FDD) tools and techniques'),('S0221','Skill in extracting information from packet captures') on conflict(id) do nothing;
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (35,1,'nice','T1323','incident-reconstruction',1,10,7);
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (35,2,'nice','T1669','incident-reconstruction',1,10,7);
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (35,2,'nice','K0760','incident-reconstruction',1,10,7);
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (35,3,'nice','K0761','incident-reconstruction',1,10,7);
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (35,1,'nice','S0221','incident-reconstruction',1,10,7);
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (35,3,'ecsf','skills:Work on operating systems, servers, clouds and relevant infrastructures','incident-reconstruction',1,10,7);
insert into agc_ctf_private.nice_statement_220(id,statement) values ('T1525','Maintain organizational knowledge management frameworks'),('T1274','Deliver knowledge management projects'),('S0557','Skill in creating knowledge maps'),('K0895','Knowledge of taxonomy models and frameworks') on conflict(id) do nothing;
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (36,2,'nice','T1525','knowledge-release',1,10,7);
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (36,3,'nice','T1274','knowledge-release',1,10,7);
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (36,1,'nice','S0557','knowledge-release',1,10,7);
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (36,1,'nice','K0895','knowledge-release',1,10,7);
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (36,3,'ecsf','knowledge:Pedagogical standards, methodologies and frameworks','knowledge-release',1,10,7);
