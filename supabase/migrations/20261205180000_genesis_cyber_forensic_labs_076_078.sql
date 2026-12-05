create function agc_ctf_private.forensic_evidence_case(m integer, secret text) returns jsonb
language plpgsql immutable strict set search_path='' as $$
declare
 h bytea:=sha256(convert_to(secret||':forensic-evidence:'||m,'UTF8')); tag text:=upper(substr(encode(h,'hex'),1,12));
 specs jsonb:='{"76":[{"file":"intake.csv","cols":["authority","seal","photo","condition","minutes"],"rule":"Wybierz wiersze z authority=YES, seal=INTACT, photo=YES i condition=RECORDED. Zsumuj minuty dokumentowania.","rows":[["YES","INTACT","YES","RECORDED",1],["YES","INTACT","YES","RECORDED",1],["NO","INTACT","YES","RECORDED",0],["YES","BROKEN","YES","RECORDED",0],["YES","INTACT","NO","RECORDED",0],["YES","INTACT","YES","MISSING",0]],"hash":false,"storage":false},{"file":"transfers.csv","cols":["from_holder","previous_holder","sent","received","receipt","minutes"],"rule":"Wybierz przekazania z from_holder=previous_holder, sent<=received, receipt=SIGNED i czasem transportu received−sent<=12. Zsumuj minutes (czas rejestracji).","rows":[["VAULT","VAULT",10,17,"SIGNED",1],["LAB","LAB",20,32,"SIGNED",1],["VAULT","LAB",10,15,"SIGNED",0],["LAB","LAB",24,23,"SIGNED",0],["VAULT","VAULT",10,23,"SIGNED",0],["LAB","LAB",20,25,"DRAFT",0]],"hash":false,"storage":false},{"file":"custody-manifest.csv","cols":["path","expected_sha256","receipt","bytes"],"rule":"Oblicz SHA-256 każdego wskazanego pliku bez modyfikacji. Wybierz kopie zgodne z manifestem, receipt=SIGNED oraz rzeczywistą długością bytes. Zsumuj bytes zaakceptowanych kopii.","rows":[],"hash":true,"storage":false},{"file":"disclosure.csv","cols":["role","scope","approval","sealed","minutes"],"rule":"Wybierz wnioski role=INVESTIGATOR, scope=CASE, approval=SIGNED, sealed=YES. Zsumuj minuty przygotowania pakietów.","rows":[["INVESTIGATOR","CASE","SIGNED","YES",1],["INVESTIGATOR","CASE","SIGNED","YES",1],["GUEST","CASE","SIGNED","YES",0],["INVESTIGATOR","ALL","SIGNED","YES",0],["INVESTIGATOR","CASE","DRAFT","YES",0],["INVESTIGATOR","CASE","SIGNED","NO",0]],"hash":false,"storage":false}],"77":[{"file":"mail-exports.csv","cols":["mailbox","folder","day","authorised","messages"],"rule":"Wybierz eksport CASE, folder SENT lub INBOX, day od 10 do 12 włącznie i authorised=YES. Zsumuj messages.","rows":[["CASE","SENT",10,"YES",1],["CASE","INBOX",12,"YES",1],["PERSONAL","INBOX",11,"YES",0],["CASE","TRASH",11,"YES",0],["CASE","INBOX",13,"YES",0],["CASE","SENT",11,"NO",0]],"hash":false,"storage":false},{"file":"mail-correlation.csv","cols":["header_id","gateway_id","header_min","gateway_min","trusted","messages"],"rule":"Wybierz wiersze, gdzie header_id=gateway_id, różnica czasu bezwzględna nie przekracza 2 minut i trusted=YES. Zsumuj messages.","rows":[["M1","M1",15,16,"YES",1],["M2","M2",22,20,"YES",1],["M1","M3",15,15,"YES",0],["M2","M2",22,25,"YES",0],["M3","M3",30,31,"NO",0],["M4","M5",40,40,"YES",0]],"hash":false,"storage":false},{"file":"mail-manifest.csv","cols":["path","expected_sha256","receipt","bytes"],"rule":"Użyj sha256sum dla każdego wskazanego syntetycznego załącznika. Wybierz zgodne skróty, receipt=SIGNED i zgodną długość bytes. Zsumuj bytes.","rows":[],"hash":true,"storage":false},{"file":"mail-packages.csv","cols":["scope","headers","log","receipt","items"],"rule":"Wybierz pakiety scope=CASE, headers=YES, log=YES, receipt=SIGNED. Zsumuj items.","rows":[["CASE","YES","YES","SIGNED",1],["CASE","YES","YES","SIGNED",1],["ALL","YES","YES","SIGNED",0],["CASE","NO","YES","SIGNED",0],["CASE","YES","NO","SIGNED",0],["CASE","YES","YES","DRAFT",0]],"hash":false,"storage":false}],"78":[{"file":"imaging.csv","cols":["writeblock","source","target","verified","minutes"],"rule":"Wybierz stanowiska writeblock=ON, source=RO, target=EMPTY, verified=YES. Zsumuj minutes.","rows":[["ON","RO","EMPTY","YES",1],["ON","RO","EMPTY","YES",1],["OFF","RO","EMPTY","YES",0],["ON","RW","EMPTY","YES",0],["ON","RO","USED","YES",0],["ON","RO","EMPTY","NO",0]],"hash":false,"storage":false},{"file":"vault-manifest.csv","cols":["path","expected_sha256","receipt","bytes"],"rule":"Zweryfikuj skróty i rozmiar każdej próbki z manifestu za pomocą sha256sum i stat. Wybierz zgodne skróty, receipt=SIGNED i zgodną długość bytes. Zsumuj bytes.","rows":[],"hash":true,"storage":false},{"file":"storage.csv","cols":["domain","primary_domain","encrypted","access","days"],"rule":"Wybierz kopie w domenie innej niż primary_domain, encrypted=YES, access=RESTRICTED i days>=30. Zsumuj days (łączna retencja zapisów).","rows":[["B","A","YES","RESTRICTED",1],["C","A","YES","RESTRICTED",1],["A","A","YES","RESTRICTED",0],["D","A","NO","RESTRICTED",0],["E","A","YES","PUBLIC",0],["F","A","YES","RESTRICTED",0]],"hash":false,"storage":true},{"file":"restore.csv","cols":["independent","hash_match","source","receipt","minutes"],"rule":"Wybierz próby independent=YES, hash_match=YES, source=RO, receipt=SIGNED. Zsumuj minutes.","rows":[["YES","YES","RO","SIGNED",1],["YES","YES","RO","SIGNED",1],["NO","YES","RO","SIGNED",0],["YES","NO","RO","SIGNED",0],["YES","YES","RW","SIGNED",0],["YES","YES","RO","DRAFT",0]],"hash":false,"storage":false}]}'::jsonb; spec jsonb; rec jsonb;
 files jsonb; sets jsonb[]; answers text[]:='{}'; selected text[]; total int; qty int; st int;i int;k int;rot int;
 id text; line text; contents text; name text; digest text; sig text; good boolean; vals text[]; p text;
begin
 if m not between 76 and 78 then raise exception 'Unsupported forensic lab';end if;
 for st in 1..4 loop
  spec:=specs->m::text->(st-1); rot:=get_byte(h,st-1)%6;selected:='{}';total:=0;files:='{}'::jsonb;
  line:='id,'||(select string_agg(value,',' order by ordinality) from jsonb_array_elements_text(spec->'cols') with ordinality);
  for i in 1..6 loop
   k:=(i+rot)%6;id:='E'||st||'-'||tag||'-'||i;
   if (spec->>'hash')::boolean then
    name:='/evidence/'||id||'.txt'; contents:='GENESIS forensic synthetic evidence '||tag||' stage='||st||' record='||i||' payload='||get_byte(h,st+i);
    digest:=encode(sha256(convert_to(contents,'UTF8')),'hex'); qty:=octet_length(contents);
    if k in (2,4) then digest:=repeat('0',64);end if;
    sig:=case when k=3 then 'DRAFT' else 'SIGNED' end;
    good:=k in (0,1);
    if k=5 then qty:=qty+1;end if;
    files:=files||jsonb_build_object(name,contents);
    line:=line||chr(10)||concat_ws(',',id,name,digest,sig,qty);
   else
    rec:=spec->'rows'->k; good:=(rec->>(jsonb_array_length(rec)-1))='1';
    qty:=5+get_byte(h,st+i)%23;
    if (spec->>'storage')::boolean then qty:=case when k=5 then 10+qty%10 else 30+qty end;end if;
    vals:=array(select value from jsonb_array_elements_text(rec) with ordinality where ordinality<jsonb_array_length(rec) order by ordinality);
    line:=line||chr(10)||concat_ws(',',id,array_to_string(vals,','),qty);
   end if;
   if good then selected:=array_append(selected,id);total:=total+qty;end if;
  end loop;
  p:='/evidence/'||(spec->>'file');
  files:=files||jsonb_build_object(p,line,'/evidence/rules-'||st||'.txt',(spec->>'rule')||' Raport: identyfikatory spełniające wszystkie warunki rosnąco, oddzielone |, następnie suma jako ostatnie pole. Nie dodawaj spacji.');
  sets[st]:=files; answers:=array_append(answers,array_to_string(selected,'|')||'|'||total);
 end loop;
 return jsonb_build_object('files',sets[1],'stage2',sets[2],'stage3',sets[3],'stage4',sets[4],'answers',answers,'review','Porównuj wszystkie bramki równocześnie, sprawdzaj rzeczywiste dane zamiast samej deklaracji i zachowaj minimalny zakres. Raporty: '||array_to_string(answers,' → '));
end $$;
revoke all on function agc_ctf_private.forensic_evidence_case(integer,text) from public,anon,authenticated;
do $migration$
declare patch record;target regprocedure;def text;
begin
 for patch in select * from(values ('console_case','if m between 74 and 75 then','if m between 76 and 78 then return agc_ctf_private.forensic_evidence_case(m,secret);end if; if m between 74 and 75 then'),
('shadow_case','m between 44 and 75','m between 44 and 78'),
('agc_ctf','between 13 and 75','between 13 and 78'),
('agc_ctf','between 26 and 75','between 26 and 78'),
('agc_ctf','version=1 and stage=3) then raise exception ''Ukończ trzy etapy operacji''','version=1 and stage=(case when p_mission between 76 and 78 then 4 else 3 end)) then raise exception ''Ukończ wymagane etapy operacji'''),
('agc_ctf_help','between 26 and 75','between 26 and 78'),
('agc_ctf_help','case p_mission when 74','case p_mission when 76 then (array[''Sprawdź zakres i udokumentowanie stanu nośnika.'',''Porównaj kolejnych posiadaczy i czasy przekazania.'',''Oblicz rzeczywiste skróty, nie przepisuj manifestu.'',''Sprawdź uprawnienia odbiorcy i zakres.''])[lvl] when 77 then (array[''Filtruj skrzynkę, folder i okres.'',''Porównaj identyfikatory i różnicę czasu.'',''Sprawdź skróty i rozmiary załączników.'',''Pakiet wymaga kompletu śladów i pokwitowania.''])[lvl] when 78 then (array[''Źródło musi być tylko do odczytu.'',''Policz skróty z rzeczywistych plików.'',''Kopie w jednej domenie nie są niezależne.'',''Sprawdź ponowny odczyt i podpis.''])[lvl] when 74'),
('agc_ctf_operation_stage','between 13 and 75','between 13 and 78'),
('agc_ctf_operation_stage','74,75 then','74,75,76,77,78 then'),
('agc_ctf_operation_stage','and s<3 then','and s<(case when p_mission between 76 and 78 then 4 else 3 end) then'),
('agc_ctf_operation_stage','''stageFiles'',case when p_mission between 44 and 75','''stageFiles'',case when p_mission between 76 and 78 then (case when s>=1 then agc_ctf_private.console_case(p_mission,r.secret)->''stage2'' else ''{}''::jsonb end)||(case when s>=2 then agc_ctf_private.console_case(p_mission,r.secret)->''stage3'' else ''{}''::jsonb end)||(case when s>=3 then agc_ctf_private.console_case(p_mission,r.secret)->''stage4'' else ''{}''::jsonb end) when p_mission between 44 and 75'),
('agc_ctf_operation_stage','''supplement'',case when p_mission between 44 and 75','''supplement'',case when p_mission between 76 and 78 and s>=1 then ''Nowe materiały zweryfikowanego etapu dostępne w archive:/evidence.'' when p_mission between 44 and 75'),
('agc_ctf_operation_stage','and s=3 then ''GENESIS{''','and s=(case when p_mission between 76 and 78 then 4 else 3 end) then ''GENESIS{'''),
('agc_ctf_stage_catalog','between 2 and 75','between 2 and 78'),
('agc_ctf_foundation_report','between 1 and 75','between 1 and 78'),
('record_assessment_stage','between 1 and 75','between 1 and 78'),
('campaign_score','case when m in (1,2) then 5 else 3 end','case when m in (1,2) then 5 when m between 76 and 78 then 4 else 3 end'))v(fn,old,new) loop
 select oid::regprocedure into strict target from pg_proc where pronamespace='agc_ctf_private'::regnamespace and proname=patch.fn;
 def:=pg_get_functiondef(target);if strpos(def,patch.old)=0 then raise exception 'Unexpected implementation %: %',target,patch.old;end if;execute replace(def,patch.old,patch.new);
 end loop;
end $migration$;
insert into agc_ctf_private.operation_catalog(mission,title,difficulty,ready) values (76,'Custody Tribunal',8,false),(77,'Mail Evidence',8,false),(78,'Preservation Vault',9,false);
insert into agc_ctf_private.nice_statement_220 values ('K0795','Knowledge of digital evidence seizure policies and procedures'),('S0471','Skill in examining digital media'),('T1542','Document original condition of digital evidence'),('K1115','Knowledge of Chain of Custody (CoC) processes and procedures'),('K0802','Knowledge of chain of custody policies and procedures'),('T1488','Enter digital media information into tracking databases'),('K1155','Knowledge of digital evidence preservation tools and techniques'),('S0589','Skill in preserving digital evidence integrity'),('T1325','Document digital evidence'),('K1154','Knowledge of digital evidence packaging tools and techniques'),('K0807','Knowledge of web mail tools and techniques'),('T1207','Collect documentary or physical evidence of cyber intrusion incidents, investigations, and operations'),('S0475','Skill in recognizing digital forensics data'),('T1199','Identify digital evidence for analysis'),('K1152','Knowledge of digital evidence extraction tools and techniques'),('S0607','Skill in collecting digital evidence'),('T2017','Acquire digital evidence'),('K1151','Knowledge of digital evidence cataloging tools and techniques'),('K0796','Knowledge of digital evidence preservation policies and procedures'),('K1153','Knowledge of digital evidence handling principles and practices'),('T1510','Preserve digital evidence'),('S0622','Skill in implementing one-way hash functions'),('S0605','Skill in storing digital evidence') on conflict do nothing;
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (76,1,'nice','K0795','custody-tribunal-1',1,10,8),
(76,1,'nice','S0471','custody-tribunal-1',1,10,8),
(76,1,'nice','T1542','custody-tribunal-1',1,10,8),
(76,1,'ecsf','tasks:Preserve and protect digital evidence and make it available to authorised stakeholders','custody-tribunal-1',1,10,8),
(76,2,'nice','K1115','custody-tribunal-2',1,10,8),
(76,2,'nice','K0802','custody-tribunal-2',1,10,8),
(76,2,'nice','T1488','custody-tribunal-2',1,10,8),
(76,3,'nice','K1155','custody-tribunal-3',1,10,8),
(76,3,'nice','S0589','custody-tribunal-3',1,10,8),
(76,3,'ecsf','skills:Collect information while preserving its integrity','custody-tribunal-3',1,10,8),
(76,4,'nice','T1325','custody-tribunal-4',1,10,8),
(76,4,'nice','K1154','custody-tribunal-4',1,10,8),
(76,4,'ecsf','tasks:Systematically and deterministic document, report and present digital forensic analysis findings and results','custody-tribunal-4',1,10,8),
(77,1,'nice','K0807','mail-evidence-1',1,10,8),
(77,1,'nice','T1207','mail-evidence-1',1,10,8),
(77,1,'ecsf','tasks:Execute the audit plan and collect evidence and measurements','mail-evidence-1',1,10,8),
(77,2,'nice','S0475','mail-evidence-2',1,10,8),
(77,2,'nice','T1199','mail-evidence-2',1,10,8),
(77,2,'ecsf','tasks:Identify, recover, extract, document and analyse digital evidence','mail-evidence-2',1,10,8),
(77,3,'nice','K1152','mail-evidence-3',1,10,8),
(77,3,'nice','S0607','mail-evidence-3',1,10,8),
(77,3,'nice','T2017','mail-evidence-3',1,10,8),
(77,3,'ecsf','skills:Collect information while preserving its integrity','mail-evidence-3',1,10,8),
(77,4,'nice','T1325','mail-evidence-4',1,10,8),
(77,4,'nice','K1151','mail-evidence-4',1,10,8),
(77,4,'ecsf','tasks:Systematically and deterministic document, report and present digital forensic analysis findings and results','mail-evidence-4',1,10,8),
(78,1,'nice','K0796','preservation-vault-1',1,10,9),
(78,1,'nice','K1155','preservation-vault-1',1,10,9),
(78,1,'nice','K1153','preservation-vault-1',1,10,9),
(78,1,'ecsf','tasks:Preserve and protect digital evidence and make it available to authorised stakeholders','preservation-vault-1',1,10,9),
(78,2,'nice','S0589','preservation-vault-2',1,10,9),
(78,2,'nice','T1510','preservation-vault-2',1,10,9),
(78,2,'nice','S0622','preservation-vault-2',1,10,9),
(78,2,'ecsf','skills:Collect information while preserving its integrity','preservation-vault-2',1,10,9),
(78,3,'nice','S0605','preservation-vault-3',1,10,9),
(78,3,'nice','K1154','preservation-vault-3',1,10,9),
(78,4,'nice','K0802','preservation-vault-4',1,10,9),
(78,4,'nice','K1155','preservation-vault-4',1,10,9),
(78,4,'ecsf','tasks:Select and customise forensics testing, analysing and reporting techniques','preservation-vault-4',1,10,9);
do $test$
declare m int;i int;st int;x jsonb;y jsonb;a jsonb;b jsonb;
begin
 for m in 76..78 loop
  for i in 1..64 loop
   x:=agc_ctf_private.forensic_evidence_case(m,'fixture-'||i);y:=agc_ctf_private.forensic_evidence_case(m,'other-'||i);
   if jsonb_array_length(x->'answers')<>4 then raise exception 'Incorrect stage count';end if;
   for st in 0..3 loop
    if x->'answers'->>st=y->'answers'->>st then raise exception 'Cross-identity answer collision';end if;
   end loop;
   a:=x->'files';
   for st in 2..4 loop
    b:=x->('stage'||st);
    if b is null or exists(select 1 from jsonb_object_keys(b) k where a ? k) then raise exception 'Stage data collision';end if;
    a:=a||b;
   end loop;
  end loop;
 end loop;
end $test$;
