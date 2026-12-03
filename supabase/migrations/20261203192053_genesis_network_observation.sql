create function agc_ctf_private.network_observation(m integer,secret text)
returns jsonb language plpgsql immutable strict set search_path='' as $$
declare seed bytea:=sha256(convert_to(secret||':observation:'||m,'UTF8')); tag text:=upper(substr(encode(seed,'hex'),1,4));
 radio text:='02:00:00:10:'||substr(tag,1,2)||':'||substr(tag,3,2);
 channel int:=1+get_byte(seed,2)%11; n int:=4+get_byte(seed,3)%13; ok int:=get_byte(seed,4)%3;
 sid text:='S-'||tag; cap text:='CAP-'||tag; octets int:=120+get_byte(seed,5); written int;
 files jsonb; supplement text; answers text[]; review text;
begin
 if m=33 then
 files:=jsonb_build_object('/evidence/odprawa.txt','Sieć służbowa nazywa się GENESIS. Wskaż obcy nadajnik tej sieci. Weryfikuj BSSID według ewidencji, potem sprawdź udane asocjacje w kontrolerze.',
 '/evidence/ewidencja.csv',E'ssid,bssid\nGENESIS,02:00:00:20:00:01',
 '/evidence/pomiar.csv',format(E'ssid,bssid,kanał\nGUEST,02:00:00:30:00:01,6\nGENESIS,%s,%s\nGENESIS,02:00:00:20:00:01,11',radio,channel));
 supplement:=format('Kontroler, BSSID %s. Próby asocjacji: %s. Odrzucone: %s. Ten sam przedział co pomiar.',radio,n,n-ok);
 answers:=array[radio||'|'||channel,n||'|'||ok,radio||'|'||case when ok>0 then 'POTWIERDZONE' else 'BRAK' end];
 review:=format('Nadajnik %s rozgłasza GENESIS na kanale %s i nie figuruje w ewidencji. Liczba udanych asocjacji to %s minus %s. Samo rozgłaszanie nazwy nie dowodzi połączenia klienta.',radio,channel,n,n-ok);
 elsif m=34 then
 written:=case when ok=0 then 0 else octets+n end;
 files:=jsonb_build_object('/evidence/alert.txt',format('O 10:15 na porcie MIR-2 monitor wskazał sesję %s. Odszukaj zapis obejmujący alert i interfejs. W ramkach sumuj wyłącznie bajty sesji z alertu. Odbiornik później potwierdzi liczbę bajtów utrwalonych na dysku.',sid),
 '/evidence/zapisy.csv',format(E'zapis,interfejs,od,do\nPRE,MIR-2,10:00,10:10\n%s,MIR-2,10:10,10:20\nALT,MIR-1,10:10,10:20',cap),
 '/evidence/ramki.csv',format(E'zapis,sesja,bajty\n%s,%s,%s\n%s,OTHER,80\n%s,%s,%s',cap,sid,octets,cap,cap,sid,n));
 supplement:=format('Dziennik odbiornika, sesja %s: zapis na dysku %s bajtów. Licznik dotyczy tylko tej sesji.',sid,written);
 answers:=array[cap||'|MIR-2',sid||'|'||(octets+n),sid||'|'||written||'|'||case when written>0 then 'ZAPIS' else 'BRAK' end];
 review:=format('Okno 10:10–10:20 na MIR-2 zawiera alert. Ramki wskazanej sesji dają %s + %s bajtów. Dopiero dziennik odbiornika pozwala ustalić skutki transmisji.',octets,n);
 else raise exception 'Nieobsługiwana operacja'; end if;
 return jsonb_build_object('files',files,'answers',answers,'supplement',supplement,'review',review||chr(10)||supplement||chr(10)||array_to_string(answers,' → '));
end $$;
revoke all on function agc_ctf_private.network_observation(integer,text) from public,anon,authenticated;
do $migration$
declare patch record; target regprocedure; def text;
begin
 for patch in select * from(values
 ('shadow_case','if m in (31,32)','if m in (33,34) then return agc_ctf_private.network_observation(m,secret);end if; if m in (31,32)'),
 ('agc_ctf','between 13 and 32','between 13 and 34'),('agc_ctf','between 26 and 32','between 26 and 34'),
 ('agc_ctf_help','between 26 and 32','between 26 and 34'),
 ('agc_ctf_help','case p_mission when 31', $hint$case p_mission when 33 then (array['Filtruj pomiar do SSID GENESIS.','Porównaj BSSID z rejestrem.','Od prób odejmij odrzucenia.','Zgłoś potwierdzenie tylko dla udanej asocjacji.'])[lvl] when 34 then (array['Sprawdź godzinę alertu.','Zapis musi obejmować MIR-2.','Zsumuj bajty dwóch ramek tej samej sesji.','Porównaj raport odbiornika z transmisją.'])[lvl] when 31$hint$),
 ('agc_ctf_operation_stage','between 13 and 32','between 13 and 34'),
 ('agc_ctf_operation_stage','when 26,27,28,29,30,31,32 then','when 26,27,28,29,30,31,32,33,34 then'),
 ('agc_ctf_operation_stage','case when p_mission in (31,32) and s>=1','case when p_mission in (33,34) and s>=1 then agc_ctf_private.network_observation(p_mission,r.secret)->>''supplement'' when p_mission in (31,32) and s>=1'),
 ('agc_ctf_stage_catalog','between 2 and 32','between 2 and 34'),('agc_ctf_foundation_report','between 1 and 32','between 1 and 34'),('record_assessment_stage','between 1 and 32','between 1 and 34')
 )v(fn,old,new) loop
 select oid::regprocedure into strict target from pg_proc where pronamespace='agc_ctf_private'::regnamespace and proname=patch.fn;
 def:=pg_get_functiondef(target);if strpos(def,patch.old)=0 then raise exception 'Unexpected implementation %',target;end if;
 execute replace(def,patch.old,patch.new);
 end loop;
end $migration$;
insert into agc_ctf_private.operation_catalog(mission,title,difficulty,ready) values(33,'Wireless Witness',7,true),(34,'Capture Window',8,true);
insert into agc_ctf_private.nice_statement_220(id,statement) values ('T1676','Survey computer and digital networks'),('S0577','Skill in troubleshooting computer networks'),('K0998','Knowledge of Wireless Local Area Network (WLAN) tools and techniques') on conflict(id) do nothing;
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (33,1,'nice','T1676','wlan-survey',1,10,7);
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (33,3,'nice','S0577','wlan-survey',1,10,7);
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (33,2,'nice','K0998','wlan-survey',1,10,7);
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (33,3,'ecsf','knowledge:Computer networks security','wlan-survey',1,10,7);
insert into agc_ctf_private.nice_statement_220(id,statement) values ('T1322','Capture network traffic associated with malicious activities'),('T1351','Determine impact of malicious activity on systems and information'),('S0221','Skill in extracting information from packet captures'),('K0855','Knowledge of debugging tools and techniques') on conflict(id) do nothing;
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (34,1,'nice','T1322','capture-correlation',1,10,8);
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (34,3,'nice','T1351','capture-correlation',1,10,8);
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (34,2,'nice','S0221','capture-correlation',1,10,8);
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (34,2,'nice','K0855','capture-correlation',1,10,8);
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (34,3,'ecsf','skills:Collect, analyse and correlate cyber threat information originating from multiple sources','capture-correlation',1,10,8);
