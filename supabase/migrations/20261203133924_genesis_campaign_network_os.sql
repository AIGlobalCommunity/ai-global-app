-- Individual evidence for the two network operating system labs in Shadow Network.
create function agc_ctf_private.network_os_case(m integer, secret text)
returns jsonb language plpgsql immutable strict set search_path='' as $$
declare
 seed bytea:=sha256(convert_to(m||':'||secret,'UTF8'));
 tag text:=upper(substr(encode(seed,'hex'),1,5));
 device text:='GW-'||tag;
 model text:='V'||(2+get_byte(seed,2)%4);
 image_id text:='IMG-'||tag;
 tunnel text:='VPN-'||(10+get_byte(seed,3)%80);
 subnet text:='10.'||(10+get_byte(seed,4)%200)||'.40.0/24';
 rack text:='R'||(1+get_byte(seed,5)%8);
 unit text:='U'||(10+get_byte(seed,6)%25);
 loss int:=get_byte(seed,7)%5;
 decision text:=case when loss>1 then 'ROLLBACK' else 'RELEASE' end;
 files jsonb; answers text[]; review text;
begin
 if m=29 then
  files:=jsonb_build_object('/evidence/zlecenie.txt',format('Wymień system bramy VoIP %s (model %s). Wymagany podpis VALID i kanał STABLE. Ruch do centrali %s musi przechodzić przez tunel %s. Wybierz profil z dokładnym prefiksem i właściwym tunelem.',device,model,subnet,tunnel),
   '/evidence/obrazy.csv',format(E'obraz,model,podpis,kanał\n%s,%s,VALID,BETA\n%s,%s,VALID,STABLE\n%s,%s,INVALID,STABLE',image_id||'-B',model,image_id,model,image_id||'-S',model),
   '/evidence/profile.csv',format(E'profil,prefiks,wyjście\nP2,%s,WAN\nP4,0.0.0.0/0,%s\nP%s,%s,%s',subnet,tunnel,10+get_byte(seed,8)%60,subnet,tunnel));
  answers:=array[image_id,'P'||(10+get_byte(seed,8)%60)||'|'||tunnel,device||'|'||image_id||'|'||subnet];
  review:=format('Na %s można zainstalować %s. Obraz beta odpada mimo ważnego podpisu, a drugi obraz stabilny ma nieważny podpis. Profil %s ogranicza trasę głosową do centrali %s. Trasa WAN omija VPN, a domyślna skierowałaby do tunelu także pozostały ruch.',device,image_id,answers[2],subnet);
 elsif m=30 then
  files:=jsonb_build_object('/evidence/zmiana.txt',format('Po wymianie urządzenia o numerze seryjnym %s porównaj odczyty PRE i POST dla tego urządzenia. RELEASE wymaga aktywnego łącza i utraty najwyżej 1 pakietu na 100 po zmianie. W przeciwnym razie ROLLBACK. Do zgłoszenia CHG-%s wpisz numer seryjny i decyzję.',device,tag),
   '/evidence/inwentarz.csv',format(E'serial,szafa,pozycja\n%s,%s,U2\n%s,%s,%s',device||'-LAB',rack,device,rack,unit),
   '/evidence/odbior.csv',format(E'serial,okno,łącze,wysłane,odebrane\n%s,PRE,UP,100,100\n%s,POST,UP,100,100\n%s,POST,UP,100,%s',device,device||'-LAB',device,100-loss));
  answers:=array[rack||'|'||unit,'UP|'||loss,'CHG-'||tag||'|'||device||'|'||decision];
  review:=format('Numer seryjny prowadzi do %s/%s. Przed zmianą wszystkie pakiety dotarły. Po zmianie łącze nadal jest aktywne, lecz ubytek wynosi %s na 100. Próg dopuszcza także dokładnie jeden utracony pakiet. Decyzja dla zgłoszenia to %s. Wynik LAB dotyczy innego urządzenia.',rack,unit,loss,decision);
 else raise exception 'Nieobsługiwana misja'; end if;
 return jsonb_build_object('files',files,'answers',answers,'review',review||chr(10)||array_to_string(answers,' → '));
end $$;
revoke all on function agc_ctf_private.network_os_case(integer,text) from public,anon,authenticated;

-- Extend the current implementations in place, retaining access and scoring wrappers.
do $migration$
declare patch record; target regprocedure; def text;
begin
 for patch in select * from (values
 ('shadow_case','case m','if m in (29,30) then return agc_ctf_private.network_os_case(m,secret); end if; case m'),
 ('agc_ctf','between 13 and 28','between 13 and 30'),
 ('agc_ctf','between 26 and 28','between 26 and 30'),
 ('agc_ctf_operation_stage','between 13 and 28','between 13 and 30'),
 ('agc_ctf_operation_stage','when 26,27,28 then','when 26,27,28,29,30 then'),
 ('agc_ctf_help','between 26 and 28','between 26 and 30'),
 ('agc_ctf_help','texts[p_mission][lvl]', $h$case p_mission when 29 then (array['Sprawdź wymagania dla modelu w zleceniu.','Porównaj podpis i kanał w obrazy.csv.','W profile.csv porównaj jednocześnie prefiks i wyjście.','W protokole zapisz bramę, identyfikator obrazu i dokładny prefiks centrali.'])[lvl] when 30 then (array['Zacznij od numeru seryjnego ze zgłoszenia.','Odszukaj szafę i pozycję urządzenia produkcyjnego.','W wierszu POST odejmij odebrane od wysłanych.','Zastosuj próg ze zmiany i zapisz numer zgłoszenia, serial oraz decyzję.'])[lvl] else texts[p_mission][lvl] end$h$),
 ('agc_ctf_stage_catalog','between 2 and 28','between 2 and 30'),
 ('agc_ctf_foundation_report','between 1 and 28','between 1 and 30'),
 ('record_assessment_stage','between 1 and 28','between 1 and 30')
 ) p(fn,old_text,new_text) loop
 select oid::regprocedure into strict target from pg_proc where pronamespace='agc_ctf_private'::regnamespace and proname=patch.fn;
 def:=pg_get_functiondef(target);
 if strpos(def,patch.old_text)=0 then raise exception 'Unexpected implementation of %',target; end if;
 execute replace(def,patch.old_text,patch.new_text);
 end loop;
end $migration$;
insert into agc_ctf_private.operation_catalog(mission,title,difficulty,ready) values
 (29,'Voice Gateway',7,true),(30,'Maintenance Window',8,true);
insert into agc_ctf_private.nice_statement_220(id,statement) values
('T1214','Install network infrastructure device operating system software'),
('T1268','Administer Virtual Private Network (VPN) devices'),
('S0035','Skill in establishing a routing schema'),
('K0159','Knowledge of Voice over IP (VoIP)'),
('K0781','Knowledge of virtual private network (VPN) systems and software'),
('T1215','Maintain network infrastructure device operating system software'),
('T0126','Install or replace network hubs, routers, and switches'),
('S0208','Skill in determining the physical location of network devices'),
('K0903','Knowledge of service desk principles and practices') on conflict(id) do nothing;
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values
(29,3,'nice','T1214','voice-gateway',1,10,7),
(29,2,'nice','T1268','voice-gateway',1,10,7),
(29,2,'nice','S0035','voice-gateway',1,10,7),
(29,1,'nice','K0159','voice-gateway',1,10,7),
(29,2,'nice','K0781','voice-gateway',1,10,7),
(29,3,'ecsf','skills:Work on operating systems, servers, clouds and relevant infrastructures','voice-gateway',1,10,7),
(30,3,'nice','T1215','maintenance-window',1,10,8),
(30,1,'nice','T0126','maintenance-window',1,10,8),
(30,1,'nice','S0208','maintenance-window',1,10,8),
(30,3,'nice','K0903','maintenance-window',1,10,8),
(30,3,'ecsf','tasks:Maintain and upgrade the security of systems, services and products','maintenance-window',1,10,8);
