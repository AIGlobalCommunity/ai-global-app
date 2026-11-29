alter table agc_ctf_private.progress drop constraint progress_mission_check, add constraint progress_mission_check check (mission between 1 and 600);
alter table agc_ctf_private.assistance drop constraint assistance_mission_check, add constraint assistance_mission_check check (mission between 1 and 600);
alter table agc_ctf_private.operation_catalog drop constraint operation_catalog_mission_check, add constraint operation_catalog_mission_check check (mission between 1 and 600);
create function agc_ctf_private.continuity_case(m integer, secret text)
returns jsonb language plpgsql immutable strict set search_path='' as $$
declare
 seed bytea:=sha256(convert_to(m::text||':'||secret,'UTF8')); target int:=get_byte(seed,0)%5;
 i int; pos int; id text; tag text; src text; owner_name text; state text; scope_name text;
 minute_now int:=400+get_byte(seed,1); lim int; gap int; last_seen int; begin_at int; finish_at int;
 duration int; zone1 text; zone2 text; file1 text; file2 text; policy text; files jsonb; answers text[];
begin
 case m
 when 20 then file1:='sensor,last_min,silence_limit_min';file2:='sensor,start_min,end_min';policy:='Assessment minute = '||minute_now||'. Escalate if silence exceeds the sensor limit, except inside a maintenance window (both endpoints inclusive).';
 when 21 then file1:='grant,service,state,scope';file2:='service,lifecycle,owner,handoff';policy:='A retired service may retain an active grant only with an APPROVED handoff. Change only the active grant that violates policy.';
 when 22 then file1:='plan,restore_minutes';file2:='plan,domain,test';policy:='PRIMARY is offline. RTO = 30 minutes. Require PASS replicas in at least two distinct surviving domains. Choose the fastest eligible plan.';
 else raise exception 'Nieobsługiwana misja'; end case;
 for i in 0..4 loop
  pos:=(i-target+5)%5;tag:=upper(substr(md5(m::text||secret||':'||i),1,9))||i;
  if m=20 then
   id:='SNS-'||tag;lim:=8+get_byte(seed,2+i)%12;
   gap:=case when pos<=1 then lim+2+get_byte(seed,9+i)%17 else lim-get_byte(seed,9+i)%6 end;
   last_seen:=minute_now-gap;begin_at:=minute_now-12;finish_at:=case when pos=1 then minute_now+5 else minute_now-1 end;
   file1:=file1||chr(10)||id||','||last_seen||','||lim;
   file2:=file2||chr(10)||id||','||begin_at||','||finish_at;
   if pos=0 then answers:=array[id,last_seen||'|'||minute_now||'|'||lim,id||'|'||(gap-lim)||'|ESCALATE'];end if;
  elsif m=21 then
   id:='GRT-'||tag;src:='SVC-'||tag;owner_name:='TEAM-'||substr(tag,6);scope_name:=(array['READ','EXPORT','APPROVE'])[1+get_byte(seed,2+i)%3];state:=case pos when 1 then 'APPROVED' else 'PENDING' end;
   file1:=file1||chr(10)||id||','||src||','||case pos when 2 then 'REVOKED' else 'ACTIVE' end||','||scope_name;
   file2:=file2||chr(10)||src||','||case when pos<=2 then 'RETIRED' else 'LIVE' end||','||owner_name||','||state;
   if pos=0 then answers:=array[id,src||'|'||owner_name||'|'||state,id||'|'||scope_name||'|REVOKE_GRANT'];end if;
  else
   id:='DR-'||tag;zone1:='A-'||substr(tag,1,3);zone2:=case pos when 1 then zone1 else 'B-'||substr(tag,4,3) end;
   duration:=case pos when 0 then 15+get_byte(seed,5+i)%6 when 4 then 24+get_byte(seed,5+i)%6 when 3 then 31+get_byte(seed,5+i)%7 else 8+get_byte(seed,5+i)%6 end;
   file1:=file1||chr(10)||id||','||duration;
   file2:=file2||chr(10)||id||',PRIMARY,PASS'||chr(10)||id||','||zone2||','||case pos when 2 then 'FAIL' else 'PASS' end||chr(10)||id||','||zone1||',PASS';
   if pos=0 then answers:=array[id,zone1||','||zone2,id||'|'||duration||'|'||(30-duration)||'|ACTIVATE'];end if;
  end if;
 end loop;
 files:=jsonb_build_object('/evidence/policy.txt',policy,(array['/evidence/heartbeats.csv','/evidence/grants.csv','/evidence/trials.csv'])[m-19],file1,(array['/evidence/windows.csv','/evidence/services.csv','/evidence/replicas.csv'])[m-19],file2);
 return jsonb_build_object('files',files,'answers',answers);
end $$;
revoke all on function agc_ctf_private.continuity_case(integer,text) from public,anon,authenticated;
insert into agc_ctf_private.operation_catalog(mission,title,difficulty,ready) values (20,'Silent Sensor',7,true),(21,'Orphan Grant',8,true),(22,'Failover Quorum',9,true);
CREATE OR REPLACE FUNCTION public.agc_ctf(p_action text, p_mission integer DEFAULT 1, p_answer text DEFAULT ''::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare me uuid:=auth.uid(); bal bigint; rec agc_ctf_private.progress%rowtype; code text; mode int; clue text;
begin
if me is null or not exists(select 1 from auth.users where id=me and not is_anonymous) then raise exception 'Zaloguj się na stałe konto'; end if;
if p_action='status' then return jsonb_build_object('balance',public.agc_coin_balance(),'tester',agc_ctf_private.is_tester(me),'available_missions',(select count(*) from agc_ctf_private.operation_catalog where ready),'missions',coalesce((select jsonb_agg(jsonb_build_object('mission',mission,'solved',solved) order by mission) from agc_ctf_private.progress where member_id=me),'[]'::jsonb)); end if;
if p_mission is null or not exists(select 1 from agc_ctf_private.operation_catalog where mission=p_mission and ready) then raise exception 'Operacja planowana — jeszcze niedostępna'; end if;
perform pg_advisory_xact_lock(731971);
select * into rec from agc_ctf_private.progress where member_id=me and mission=p_mission;
if not found then
if p_action<>'unlock' then raise exception 'Odblokuj misję'; end if;
if not agc_ctf_private.is_tester(me) and p_mission>1 and not exists(select 1 from agc_ctf_private.progress where member_id=me and mission=p_mission-1 and solved) then raise exception 'Ukończ poprzednią misję'; end if;
select coalesce(sum(amount),0) into bal from public.agc_coin_ledger where member_id=me;
if p_mission>10 and not agc_ctf_private.is_tester(me) and bal<10 then raise exception 'Za mało GCO'; end if;
if p_mission>10 and not agc_ctf_private.is_tester(me) then insert into public.agc_coin_ledger(member_id,amount,reason,request_id) values(me,-10,'Cyber War CTF: '||p_mission,gen_random_uuid()); end if;
insert into agc_ctf_private.progress(member_id,mission,secret) values(me,p_mission,replace(gen_random_uuid()::text,'-','')) returning * into rec;
end if;
code:='GENESIS{'||substr(rec.secret,1,8+p_mission/4)||'}'; mode:=(p_mission-1)%10;
if p_action='submit' then if p_mission=1 and not rec.solved and not exists(select 1 from agc_ctf_private.foundation_stage where member_id=me and mission=1 and version=2 and stage=5) then raise exception 'Ukończ raport OP001';end if; if (p_mission between 3 and 8 or p_mission between 13 and 22) and not rec.solved and not exists(select 1 from agc_ctf_private.foundation_stage where member_id=me and mission=p_mission and version=1 and stage=3) then raise exception 'Ukończ trzy etapy operacji'; end if; if p_mission=2 and not rec.solved and not exists(select 1 from agc_ctf_private.foundation_stage where member_id=me and mission=2 and stage=5 and version=1) then raise exception 'Ukończ raport OP002'; end if; if p_mission in (9,10,11,12) and not exists (select 1 from agc_ctf_private.lab_state where member_id=me and mission=p_mission and stage=3) then raise exception 'Ukończ etapy analizy przed zatwierdzeniem flagi'; end if;
if rec.last_attempt>now()-interval '2 seconds' then raise exception 'Odczekaj 2 sekundy'; end if;
update agc_ctf_private.progress set last_attempt=now(),solved=solved or trim(p_answer)=code where member_id=me and mission=p_mission returning * into rec;
return jsonb_build_object('solved',rec.solved);
end if;
if p_action not in ('unlock','open') then raise exception 'Nieznana operacja'; end if;
if p_mission between 20 and 22 then return jsonb_build_object('mission',p_mission,'mode',mode,'files',agc_ctf_private.continuity_case(p_mission,rec.secret)->'files','solved',rec.solved,'balance',public.agc_coin_balance());end if;
if p_mission between 17 and 19 then return jsonb_build_object('mission',p_mission,'mode',mode,'files',agc_ctf_private.assurance_case(p_mission,rec.secret)->'files','solved',rec.solved,'balance',public.agc_coin_balance());end if;
if p_mission in (15,16) then return jsonb_build_object('mission',p_mission,'mode',mode,'files',agc_ctf_private.audit_case(p_mission,rec.secret)->'files','solved',rec.solved,'balance',public.agc_coin_balance());end if;
if p_mission in (13,14) then return jsonb_build_object('mission',p_mission,'mode',mode,'files',agc_ctf_private.recovery_case(p_mission,rec.secret)->'files','solved',rec.solved,'balance',public.agc_coin_balance());end if;
clue:=case mode when 0 then encode(convert_to(code,'UTF8'),'hex') when 1 then encode(convert_to(code,'UTF8'),'base64') when 2 then reverse(code) when 3 then encode(convert_to(reverse(code),'UTF8'),'hex') when 4 then '2026-11-27 INFO health=ok'||chr(10)||'2026-11-27 WARN incident=confirmed evidence='||code||chr(10)||'2026-11-27 INFO health=ok' when 5 then jsonb_build_object('status','quarantined','evidence',code)::text when 6 then 'src,dst,action,payload'||chr(10)||'192.0.2.1,192.0.2.20,allow,heartbeat'||chr(10)||'192.0.2.30,192.0.2.40,deny,'||code when 7 then '[public]'||chr(10)||'debug=false'||chr(10)||'[incident]'||chr(10)||'artifact='||code when 8 then '<report><status>confirmed</status><evidence>'||code||'</evidence></report>' else 'sequence=3:'||substr(code,9)||chr(10)||'sequence=1:'||substr(code,1,4)||chr(10)||'sequence=2:'||substr(code,5,4) end;
if p_mission in (9,10,11,12) then clue:='R17_SERVER_LAB'; end if; return jsonb_build_object('mission',p_mission,'mode',mode,'case_tag',case when p_mission between 3 and 8 then substr(rec.secret,19,8) end,'signal_id',case when p_mission=2 then substr(rec.secret,9,8) end,'clue',clue,'solved',rec.solved,'balance',public.agc_coin_balance());
end $function$
;
CREATE OR REPLACE FUNCTION public.agc_ctf_operation_stage(p_mission integer, p_action text, p_stage integer, p_answer text DEFAULT ''::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
 me uuid:=auth.uid(); r agc_ctf_private.progress%rowtype; s integer; tag text; flag text;
 stream text; digest_hex text; expected text[]; accepted boolean:=false;
begin
 if me is null or not exists(select 1 from auth.users where id=me and not is_anonymous) then raise exception 'Zaloguj się'; end if;
 if p_mission is null or (p_mission not between 3 and 8 and p_mission not between 13 and 22) or p_action is null or p_action not in ('state','answer') then raise exception 'Nieobsługiwana operacja'; end if;
 perform pg_advisory_xact_lock(731971);
 select * into strict r from agc_ctf_private.progress where member_id=me and mission=p_mission;
 insert into agc_ctf_private.foundation_stage(member_id,mission,stage,version) values(me,p_mission,0,1) on conflict do nothing;
 select stage into strict s from agc_ctf_private.foundation_stage where member_id=me and mission=p_mission for update;
 if p_action='answer' and p_stage=s and s<3 then
  tag:=substr(r.secret,19,8);
  flag:='GENESIS{'||substr(r.secret,1,8+p_mission/4)||'}';
  case p_mission
   when 20,21,22 then expected:=array(select jsonb_array_elements_text(agc_ctf_private.continuity_case(p_mission,r.secret)->'answers'));
   when 17,18,19 then expected:=array(select jsonb_array_elements_text(agc_ctf_private.assurance_case(p_mission,r.secret)->'answers'));
   when 15,16 then expected:=array(select jsonb_array_elements_text(agc_ctf_private.audit_case(p_mission,r.secret)->'answers'));
   when 13,14 then expected:=array(select jsonb_array_elements_text(agc_ctf_private.recovery_case(p_mission,r.secret)->'answers'));
   when 3,4 then
    stream:=case when p_mission=3 then reverse(flag) else encode(convert_to(reverse(flag),'UTF8'),'hex') end;
    expected:=array[tag||'-x',stream,case when p_mission=3 then 'REVERSE' else 'HEX+REVERSE' end||'|'||flag];
   when 5 then expected:=array['REQ-'||tag,'identity,proxy,endpoint','usr-'||(100+(3+get_byte(decode(tag,'hex'),0)%7)%5)||'|REQ-'||tag||'|CONTAIN'];
   when 6 then
    stream:=jsonb_build_object('status','quarantined','evidence',flag)::text;
    digest_hex:=encode(sha256(convert_to(stream,'UTF8')),'hex');
    expected:=array['DOC-'||tag,digest_hex,'DOC-'||tag||'|'||flag||'|PRESERVE'];
   when 7 then expected:=array['F-'||tag,'192.0.2.45|198.51.100.77|DNS','F-'||tag||'|'||flag];
   when 8 then expected:=array['CHK-001,CHK-003,CHK-005,CHK-009','/srv/genesis/keys.env|0644|0600','GCW-'||tag||'|'||flag||'|REMEDIATE'];
  end case;
  accepted:=coalesce(trim(p_answer)=expected[s+1],false);
  if accepted then
   s:=s+1;
   update agc_ctf_private.foundation_stage set stage=s where member_id=me and mission=p_mission;
   perform agc_ctf_private.record_assessment_stage(me,p_mission,s,1);
  end if;
 end if;
 return jsonb_build_object('stage',s,'accepted',accepted,'flag',case when p_mission between 13 and 22 and s=3 then 'GENESIS{'||substr(r.secret,1,8+p_mission/4)||'}' end);
end $function$
;
CREATE OR REPLACE FUNCTION public.agc_ctf_help(p_mission integer, p_action text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare me uuid:=auth.uid(); r agc_ctf_private.progress%rowtype; a agc_ctf_private.assistance%rowtype; m int; flag text; lvl int; cost int; bal bigint; bought boolean; texts text[][]:=array[['Zbadaj ślady transmisji.','Sprawdź gateway, SOC i archive.','Rozpoznaj kodowanie bajtów.','cat /evidence/payload.hex; decode hex <dane>'],['Zbadaj transmisje.','Sprawdź gateway, SOC i vault.','Rozpoznaj kodowanie tekstowe.','ls /signals; decodefile base64 <ścieżka>'],['Ustal kolejność fragmentów.','Sprawdź SOC i workstation.','Połącz fragmenty i odwróć tekst.','cat /evidence/order.csv; joinfiles <ścieżki>; reverse <tekst>'],['Ustal format fragmentów.','Sprawdź SOC i archive.','Połącz, dekoduj HEX i odwróć.','joinfiles <ścieżki>; decode hex <tekst>; reverse <tekst>'],['Skoreluj incydent.','Sprawdź log gateway i SOC.','Powiąż identyfikatory REQ.','cat /logs/incident.log; cat /evidence/correlation.csv'],['Zweryfikuj dowody.','Sprawdź SOC i vault.','Porównaj SHA-256 z manifestem.','cat /evidence/manifest.csv; sha256sum <ścieżka>'],['Zbadaj nietypowy ruch.','Sprawdź gateway i SOC.','Skoreluj przepływy i pakiety.','cat /captures/packets.csv; cat /evidence/flow-index.csv'],['Porównaj konfigurację z polityką.','Sprawdź SOC i gateway.','Wykryj odstępstwa i odtwórz zmiany.','cat /policy/baseline.csv; cat /etc/ssh/sshd_config'],['Skoreluj dokumenty.','Sprawdź archive i manifest SOC.','Porównaj integralność, ticket i czas.','ls /documents; metadata ID; sha256sum ID; timeline'],['Sprawdź integralność bloków.','Sprawdź vault i manifest.','Odrzuć błędne sumy, uporządkuj offsety.','ls /blocks; sha256sum ID; reconstruct ID,ID,...'],['Skoreluj anomalie logowania.','Sprawdź dokumenty IAM w archive.','Powiąż MFA, urządzenie i zmianę roli.','ls; cat ID; timeline; raport DECYZJA|KONTO|DOWODY|TYPY'],['Zbadaj zachowanie artefaktów.','Sprawdź raporty w archive.','Porównaj IOC, procesy i zachowanie.','ls; cat ID; strings ID; hexdump ID'],['Rozdziel integralność pliku i ciągłość przekazania.','Porównaj transfers.csv z manifest.csv na archive.','Sprawdź pokwitowanie odbiorcy, a potem skrót wybranego materiału.','connect archive, cat /evidence/transfers.csv, sha256sum /evidence/ID.txt'],['Porównaj cele odtworzenia po incydencie.','Odczytaj policy.txt i trials.csv na archive.','Odrzuć FAIL i przekroczenia obu limitów. Porównaj wiek pozostałych kopii.','connect archive, cat /evidence/trials.csv, sha256sum /evidence/ID.txt'],['Zacznij od praw roli.','Na archive porównaj acl.csv i exceptions.csv.','Dopasuj wyjątek po ID reguły i sprawdź jego ważność.','cat /evidence/policy.txt i cat /evidence/exceptions.csv'],['Szukaj wspólnego śladu alertu integralności.','Na archive porównaj events.csv i clocks.csv.','Odejmij przesunięcie źródła od czasu lokalnego.','cat /evidence/clocks.csv oraz grep INTEGRITY_ALERT /evidence/events.csv'],['Ustal minimum dla klasy.','Porównaj retention.csv i waivers.csv.','Wyłącz aktywne odstępstwa i oblicz niedobór.','cat /evidence/policy.txt oraz cat /evidence/waivers.csv'],['Sprawdź zakres polityki.','Powiąż certificates.csv i deployments.csv po ID.','Sprawdź stan serwisu i gotowość następcy.','cat /evidence/certificates.csv oraz cat /evidence/deployments.csv'],['Zacznij od statusu pieczęci.','Porównaj manifest.csv z plikami.','Oblicz SHA-256 każdej kopii SEALED.','sha256sum /evidence/ID.txt pozwala sprawdzić rzeczywistą treść.'],['Ustal minutę oceny.','Połącz heartbeats.csv z windows.csv po ID.','Sprawdź, czy okno obejmuje minutę oceny.','W archive odczytaj policy.txt. Od wieku sygnału odejmij limit.'],['Sprawdź stan usługi i grantu osobno.','Powiąż grants.csv z services.csv po ID usługi.','APPROVED pozwala zachować dostęp.','Porównaj wpisy RETIRED z aktywnymi grantami i decyzją właściciela.'],['Odczytaj RTO i identyfikator niedostępnego ośrodka.','Połącz trials.csv z replicas.csv po planie.','Policz różne pozostałe domeny z wynikiem PASS.','Wśród planów spełniających kworum oraz RTO wybierz najkrótszy czas.']]; hints text[]:=array['Użyj decode hex.','Użyj decode base64.','Użyj reverse.','Najpierw decode hex, potem reverse.','Szukaj WARN.','Szukaj pola evidence.','Szukaj deny.','Szukaj artifact.','Szukaj elementu evidence.','Ułóż sequence 1, 2, 3.'];
begin
if me is null or not exists(select 1 from auth.users where id=me and not is_anonymous) then raise exception 'Zaloguj się'; end if;
perform pg_advisory_xact_lock(731971);
if p_action='status' then return jsonb_build_object('points',coalesce((select sum(case when agc_ctf_private.is_tester(me) then 1000 else 1000-200*coalesce(h.hint::int,0)-500*coalesce(h.review::int,0) end) from agc_ctf_private.progress p left join agc_ctf_private.assistance h using(member_id,mission) where p.member_id=me and p.solved),0)); end if;
if not exists(select 1 from agc_ctf_private.operation_catalog where mission=p_mission and ready) then raise exception 'Operacja planowana'; end if; select * into r from agc_ctf_private.progress where member_id=me and mission=p_mission; if not found then raise exception 'Odblokuj zadanie'; end if;
insert into agc_ctf_private.assistance(member_id,mission) values(me,p_mission) on conflict do nothing;
select * into a from agc_ctf_private.assistance where member_id=me and mission=p_mission;
m:=(p_mission-1)%10+1; flag:='GENESIS{'||substr(r.secret,1,8+p_mission/4)||'}';
if p_action='hint_status' then return jsonb_build_object('levels',coalesce((select jsonb_agg(level order by level) from agc_ctf_private.hint_purchase where member_id=me and arena=false and mission=p_mission),'[]'::jsonb)); end if;
if p_action='hint' or p_action ~ '^hint[1-4]$' then
lvl:=case when p_action='hint' then 1 else right(p_action,1)::int end;
cost:=(array[1,2,3,5])[lvl];
select exists(select 1 from agc_ctf_private.hint_purchase where member_id=me and arena=false and mission=p_mission and level=lvl) into bought;
if not bought then
if not agc_ctf_private.is_tester(me) and not r.solved then
if lvl>1 and not exists(select 1 from agc_ctf_private.hint_purchase where member_id=me and arena=false and mission=p_mission and level=lvl-1) then raise exception 'Najpierw odblokuj poprzedni poziom'; end if;
select coalesce(sum(amount),0) into bal from public.agc_coin_ledger where member_id=me;
if bal<cost then raise exception 'Za mało GCO'; end if;
insert into public.agc_coin_ledger(member_id,amount,reason,request_id) values(me,-cost,'Cyber War hint campaign '||p_mission||'/'||lvl,gen_random_uuid());
end if;
insert into agc_ctf_private.hint_purchase values(me,false,p_mission,lvl);
end if;
return jsonb_build_object('text',texts[p_mission][lvl],'level',lvl,'balance',public.agc_coin_balance());
end if;
if p_action='review' then
if not r.solved and not exists(select 1 from auth.users u where u.id=me and lower(u.email)='mpiw123@gmail.com') then raise exception 'Omówienie dostępne po zaliczeniu flagi'; end if;
insert into agc_ctf_private.assessment_review_exposure(member_id,mission) values(me,p_mission) on conflict do nothing;
if p_mission between 20 and 22 then return jsonb_build_object('text',(array['Odejmij czas ostatniego sygnału od minuty oceny. Sprawdź przedział prac. Eskaluj przekroczenie poza oknem i podaj nadwyżkę ponad limit.','Dla aktywnych grantów sprawdź stan usługi. Przy wycofanej usłudze zachowaj dostęp tylko po zatwierdzonym przejęciu. Wskaż zakres konkretnego grantu.','Pomiń ośrodek podstawowy i nieudane próby. Policz różne domeny zamiast liczby replik. Porównaj czas poprawnych planów i oblicz zapas do RTO.'])[p_mission-19]||chr(10)||array_to_string(array(select jsonb_array_elements_text(agc_ctf_private.continuity_case(p_mission,r.secret)->'answers')),chr(10))||chr(10)||flag);end if;
if p_mission between 17 and 19 then return jsonb_build_object('text',(array['Porównaj retencję z wymogiem klasy. Połącz źródło z odstępstwem po ID. Dla niedoboru bez ważnego wyjątku oblicz brakujące dni.','Zastosuj próg dni do aktywnych serwisów. Sprawdź gotowość następcy i przypisz odnowienie właścicielowi wdrożenia.','Porównaj skróty kopii SEALED z wartościami z chwili przejęcia. Oddziel zmienioną kopię i zachowaj oryginał.'])[p_mission-16]||chr(10)||array_to_string(array(select jsonb_array_elements_text(agc_ctf_private.assurance_case(p_mission,r.secret)->'answers')),chr(10))||chr(10)||flag);end if;
if p_mission in (15,16) then return jsonb_build_object('text',case when p_mission=15 then 'Polityka READER dopuszcza READ. Połącz ACL z rejestrem wyjątków po ID. Zachowaj aktywny wyjątek i usuń wyłącznie nadmiarowe EXPORT dla wygasłego wyjątku.' else 'Znajdź trace kończący się INTEGRITY_ALERT. Dla każdego źródła oblicz UTC = local_sec − offset_sec. Posortuj zdarzenia według UTC i odejmij czas pierwszego od ostatniego.' end||chr(10)||array_to_string(array(select jsonb_array_elements_text(agc_ctf_private.audit_case(p_mission,r.secret)->'answers')),chr(10))||chr(10)||flag);end if;
if p_mission in (13,14) then return jsonb_build_object('text',case when p_mission=13 then 'W transfers.csv znajdź podpisaną wysyłkę bez potwierdzenia odbioru. Oblicz SHA-256 materiału i porównaj go z manifestem. Zgodny skrót potwierdza integralność, ale luka w przekazaniu wymaga wstrzymania wydania.' else 'Z trials.csv wybierz kopię PASS mieszczącą się w RPO i RTO. Porównaj wiek kopii oraz czas odtworzenia z polityką i zweryfikuj SHA-256 pliku względem manifestu.' end||chr(10)||'Odpowiedzi etapów: '||array_to_string(array(select jsonb_array_elements_text(agc_ctf_private.recovery_case(p_mission,r.secret)->'answers')),chr(10))||chr(10)||flag);end if;
return jsonb_build_object('text','1. scan; 2. connect soc; 3. cat /logs/audit.log; 4. połącz się z hostem wskazanym w logu i odczytaj plik w /evidence; 5. '||hints[m]||' 6. Prześlij flagę: '||flag);
end if; raise exception 'Nieznana operacja'; end $function$
;
CREATE OR REPLACE FUNCTION public.agc_ctf_stage_catalog()
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select coalesce(jsonb_agg(to_jsonb(m)||jsonb_build_object('description',n.statement) order by mission,stage,framework,element_id),'[]')
 from agc_ctf_private.assessment_stage_map m left join agc_ctf_private.nice_statement_220 n on m.framework='nice' and n.id=m.element_id
 where (mission=1 and assessment_version=2) or (mission between 2 and 22 and assessment_version=1)
$function$
;
CREATE OR REPLACE FUNCTION public.agc_ctf_foundation_report(p_mission integer)
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select jsonb_build_object('stage',coalesce(l.stage,s.stage,0),'solved',p.solved,
   'hints',(select count(*) from agc_ctf_private.hint_purchase h where h.member_id=p.member_id and h.mission=p.mission and not h.arena),
   'nice',count(distinct e.element_id) filter(where e.framework='nice'),
   'ecsf',count(distinct e.element_id) filter(where e.framework='ecsf'))
 from agc_ctf_private.progress p
 left join agc_ctf_private.foundation_stage s using(member_id,mission)
 left join agc_ctf_private.lab_state l using(member_id,mission)
 left join agc_ctf_private.assessment_stage_evidence e using(member_id,mission)
 where p.member_id=auth.uid() and p.mission=p_mission and p_mission between 1 and 22
 group by p.member_id,p.mission,s.stage,l.stage,p.solved
$function$
;
CREATE OR REPLACE FUNCTION agc_ctf_private.record_assessment_stage(p_member uuid, p_mission integer, p_stage integer, p_version integer)
 RETURNS void
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare hints integer[]; reviewed boolean;
begin
if p_member is distinct from auth.uid() or p_member is null then raise exception 'Unauthorized'; end if;
select coalesce(array_agg(level order by level),'{}'::integer[]) into hints from agc_ctf_private.hint_purchase where member_id=p_member and mission=p_mission and not arena;
select exists(select 1 from agc_ctf_private.assessment_review_exposure where member_id=p_member and mission=p_mission) into reviewed;
insert into agc_ctf_private.assessment_stage_evidence(member_id,mission,stage,assessment_version,framework,element_id,facet,weight,difficulty,hint_levels,review_seen,assistance)
select p_member,mission,stage,assessment_version,framework,element_id,facet,weight,difficulty,hints,reviewed,case when reviewed or cardinality(hints)>0 then 'assisted' when p_mission between 1 and 22 then 'independent' else 'unknown' end from agc_ctf_private.assessment_stage_map where mission=p_mission and stage=p_stage and assessment_version=p_version on conflict do nothing;
end $function$
;
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (20,1,'nice','K0971','sensor',1,10,7),(20,2,'nice','S0859','sensor',1,10,7),(20,3,'nice','T1489','sensor',1,10,7),(20,3,'ecsf','skills:Manage and analyse log files','sensor',1,10,7),(21,1,'nice','K0685','orphan',1,10,8),(21,2,'nice','S0950','orphan',1,10,8),(21,3,'nice','T1548','orphan',1,10,8),(21,3,'ecsf','tasks:Monitor effectiveness of cybersecurity controls and risk levels','orphan',1,10,8),(22,1,'nice','K0701','quorum',1,10,9),(22,2,'nice','S0532','quorum',1,10,9),(22,3,'nice','T1275','quorum',1,10,9),(22,3,'ecsf','tasks:Evaluate the resilience of the cybersecurity controls and mitigation actions taken after a cybersecurity or data breach incident','quorum',1,10,9);
