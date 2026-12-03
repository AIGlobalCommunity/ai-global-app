create function agc_ctf_private.shadow_board(m integer,secret text)
returns jsonb language plpgsql immutable strict set search_path='' as $$
declare seed bytea:=sha256(convert_to(secret||':board:'||m,'UTF8')); tag text:=upper(substr(encode(seed,'hex'),1,5)); variant int:=get_byte(seed,3)%2;
 tokens text[]:=array['kopia','sprzeciw']; target text:=tokens[1+variant]; other text:=tokens[2-variant];
 floor_a int:=2+get_byte(seed,4)%3; floor_b int:=2+get_byte(seed,5)%3; k int:=get_byte(seed,6)%2;
 rows jsonb; spec jsonb; files jsonb; supp text; ans text[]; review text;
begin
 if m=37 then
 rows:=jsonb_build_array(jsonb_build_array('A','PILNE '||upper(target),'DPO'),jsonb_build_array('B',target||' dokumentu','DPO'),jsonb_build_array('C','anuluj '||target,'SOC'),jsonb_build_array('D',other||' pilne','SOC'),jsonb_build_array('E','kopia zapasowa','SOC'));
 if target='kopia' then rows:=jsonb_set(rows,'{4,1}',to_jsonb('kopiarka zapasowa'::text));end if;
 spec:=jsonb_build_object('samples',rows,'tokens',tokens,'case',tag);
 files:=jsonb_build_object('/evidence/kontrakt.xml',format('<schema><in name="ticket"><field name="ref" class="public"/><field name="body" class="internal"/><field name="contact" class="restricted"/></in><out zone="status" required="ref" allowed="ref"/><out zone="DPO" allowed="ref body contact"/></schema>'),
 '/evidence/mandat.txt','Zbuduj regułę językową klasyfikującą sprawy według wszystkich etykiet referencyjnych. Dopasowanie całych słów bez względu na wielkość liter. Anulowanie unieważnia żądanie. Następnie zaprojektuj minimalną projekcję XML dla publicznego statusu. Wstrzymaj odpowiedź zawierającą pole spoza kontraktu.');
 supp:=format('Próba publikacji %s: <status><ref>%s</ref>%s</status>. Podaj pole naruszające kontrakt albo BRAK; przy naruszeniu skieruj sprawę do DPO.',tag,tag,case when k=0 then '<contact>kontakt testowy</contact>' else '' end);
 ans:=array[upper(target)||'|ANULUJ','STATUS|REF',tag||'|'||case when k=0 then 'CONTACT|DPO' else 'BRAK|PUBLIKUJ' end];
 review:='Sam wyraz kluczowy przechwytuje również wycofane żądanie. Oddziel decyzję o adresacie od zakresu ujawnianych danych. Publiczna odpowiedź może zawierać tylko ref.';
 elsif m=38 then
 rows:=jsonb_build_array(jsonb_build_array('L-'||tag,floor_a,floor_b,'TAK'),jsonb_build_array('M-'||tag,floor_a-1,5,'NIE'),jsonb_build_array('N-'||tag,5,floor_b-1,'NIE'),jsonb_build_array('P-'||tag,5,5,'TAK'));
 spec:=jsonb_build_object('samples',rows,'case',tag);
 files:=jsonb_build_object('/evidence/mandat.txt','Zaprojektuj profil kwalifikacyjny audytora. Oba wyniki prób pracy (dowody i odtwarzalność) są odrębnymi wymaganiami minimalnymi. Odtwórz progi zgodne ze wszystkimi ocenami kalibracyjnymi. W opisie stanowiska powiąż zadanie oceny kwalifikacji z umiejętnością formułowania wymagań. Przy odwołaniu uznaj wyłącznie powtórkę podpisaną przez niezależnego audytora.',
 '/evidence/nice.txt','Zadania: T1449 ocena standardów kwalifikacji; T1459 opracowanie opisu stanowiska. Umiejętności: S0633 opracowywanie wymagań kwalifikacyjnych; S0221 ekstrakcja danych z zapisu pakietów. Projekt opisu: ocena zgodności kwalifikacji + opracowanie minimalnych wymagań.');
 supp:=format('Odwołanie M-%s. Niezależny audytor podpisał nową ocenę dowodów %s. Przełożony proponuje 5 bez niezależnej próby. Drugi wymiar bez zmiany. Podaj identyfikator, uznany wynik i decyzję.',tag,floor_a-k);
 ans:=array[floor_a||'|'||floor_b,'T1449|S0633','M-'||tag||'|'||(floor_a-k)||'|'||case when k=0 then 'DOPUSC' else 'ODROCZ' end];
 review:='Dwie osoby z wysokim wynikiem jednego wymiaru ujawniają słabość kryterium średniej. Dodatkowe punkty w drugim wymiarze nie naprawiają braku minimum w pierwszym. W odwołaniu przelicz tylko wynik potwierdzony niezależnym badaniem.';
 else raise exception 'Nieobsługiwana operacja';end if;
 select jsonb_agg(v order by md5(secret||v::text)) into rows from jsonb_array_elements(rows) v;
 spec:=jsonb_set(spec,'{samples}',rows);
 return jsonb_build_object('files',files||jsonb_build_object('/evidence/board.json',spec::text),'answers',ans,'supplement',supp,'review',review||chr(10)||supp||chr(10)||array_to_string(ans,' → '));
end $$;
revoke all on function agc_ctf_private.shadow_board(integer,text) from public,anon,authenticated;
do $migration$
declare patch record; target regprocedure; def text;
begin
 for patch in select * from(values
 ('shadow_case','if m in (35,36)','if m in (37,38) then return agc_ctf_private.shadow_board(m,secret);end if; if m in (35,36)'),
 ('agc_ctf','between 13 and 36','between 13 and 38'),('agc_ctf','between 26 and 36','between 26 and 38'),
 ('agc_ctf_help','between 26 and 36','between 26 and 38'),
 ('agc_ctf_help','case p_mission when 35', $hint$case p_mission when 37 then (array['Przeczytaj dwa dodatnie przykłady.','Wyjątek musi usunąć przypadek anulowania.','Odczytaj atrybut allowed dla status.','Porównaj każde pole próbki z kontraktem.'])[lvl] when 38 then (array['Szukaj pary granicznej dla każdego wymiaru.','Nie kompensuj jednego braku drugim wynikiem.','Rozróżnij zadanie oceny od umiejętności tworzenia wymagań.','Oceń wyłącznie powtórkę podpisaną niezależnie.'])[lvl] when 35$hint$),
 ('agc_ctf_operation_stage','between 13 and 36','between 13 and 38'),
 ('agc_ctf_operation_stage','when 26,27,28,29,30,31,32,33,34,35,36 then','when 26,27,28,29,30,31,32,33,34,35,36,37,38 then'),
 ('agc_ctf_operation_stage','case when p_mission in (35,36) and s>=1','case when p_mission in (37,38) and s>=1 then agc_ctf_private.shadow_board(p_mission,r.secret)->>''supplement'' when p_mission in (35,36) and s>=1'),
 ('agc_ctf_stage_catalog','between 2 and 36','between 2 and 38'),('agc_ctf_foundation_report','between 1 and 36','between 1 and 38'),('record_assessment_stage','between 1 and 36','between 1 and 38')
 )v(fn,old,new) loop
 select oid::regprocedure into strict target from pg_proc where pronamespace='agc_ctf_private'::regnamespace and proname=patch.fn;
 def:=pg_get_functiondef(target);if strpos(def,patch.old)=0 then raise exception 'Unexpected implementation %',target;end if;
 execute replace(def,patch.old,patch.new);
 end loop;
end $migration$;
insert into agc_ctf_private.operation_catalog(mission,title,difficulty,ready) values(37,'Intent Relay',5,true),(38,'Blind Panel',6,true);
insert into agc_ctf_private.nice_statement_220(id,statement) values ('T1152','Develop cybersecurity designs for systems and networks that require processing of multiple data classification levels'),('T1846','Develop natural language processing tools'),('S0252','Skill in processing collected data for follow-on analysis'),('K0176','Knowledge of Extensible Markup Language (XML) schemas') on conflict(id) do nothing;
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (37,2,'nice','T1152','intent-routing',1,10,5);
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (37,1,'nice','T1846','intent-routing',1,10,5);
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (37,1,'nice','S0252','intent-routing',1,10,5);
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (37,2,'nice','K0176','intent-routing',1,10,5);
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (37,3,'ecsf','tasks:Act as a key contact point to handle queries and complaints regarding data processing','intent-routing',1,10,5);
insert into agc_ctf_private.nice_statement_220(id,statement) values ('T1449','Determine if qualification standards meet organizational functional requirements and comply with industry standards'),('T1459','Develop standardized cybersecurity position descriptions using the NICE Framework'),('S0633','Skill in developing position qualification requirements'),('K0902','Knowledge of the NIST Workforce Framework for Cybersecurity (NICE Framework)') on conflict(id) do nothing;
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (38,3,'nice','T1449','qualification-audit',1,10,6);
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (38,2,'nice','T1459','qualification-audit',1,10,6);
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (38,1,'nice','S0633','qualification-audit',1,10,6);
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (38,2,'nice','K0902','qualification-audit',1,10,6);
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (38,3,'ecsf','skills:Follow and practice auditing frameworks, standards and methodologies','qualification-audit',1,10,6);
