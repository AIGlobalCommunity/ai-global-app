create function public.agc_ctf_operation_stage(p_mission integer,p_action text,p_stage integer,p_answer text default '')
returns jsonb language plpgsql security definer set search_path='' as $$
declare
 me uuid:=auth.uid(); r agc_ctf_private.progress%rowtype; s integer; tag text; flag text;
 stream text; digest_hex text; expected text[]; accepted boolean:=false;
begin
 if me is null or not exists(select 1 from auth.users where id=me and not is_anonymous) then raise exception 'Zaloguj się'; end if;
 if p_mission is null or p_mission not between 3 and 8 or p_action is null or p_action not in ('state','answer') then raise exception 'Nieobsługiwana operacja'; end if;
 perform pg_advisory_xact_lock(731971);
 select * into strict r from agc_ctf_private.progress where member_id=me and mission=p_mission;
 insert into agc_ctf_private.foundation_stage(member_id,mission,stage,version) values(me,p_mission,0,1) on conflict do nothing;
 select stage into strict s from agc_ctf_private.foundation_stage where member_id=me and mission=p_mission for update;
 if p_action='answer' and p_stage=s and s<3 then
  tag:=substr(r.secret,19,8);
  flag:='GENESIS{'||substr(r.secret,1,8+p_mission/4)||'}';
  case p_mission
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
 return jsonb_build_object('stage',s,'accepted',accepted);
end $$;
revoke all on function public.agc_ctf_operation_stage(integer,text,integer,text) from public,anon;
grant execute on function public.agc_ctf_operation_stage(integer,text,integer,text) to authenticated;
insert into agc_ctf_private.assessment_stage_map (mission,stage,assessment_version,framework,element_id,facet,weight,difficulty) values
(3,1,1,'nice','T1199','reversed-fragments',10,7),
(3,2,1,'nice','S0608','reversed-fragments',10,7),
(3,3,1,'nice','K1152','reversed-fragments',10,7),
(3,3,1,'ecsf','tasks:Identify, recover, extract, document and analyse digital evidence','reversed-fragments',10,7),
(4,1,1,'nice','T1199','layered-hex',10,8),
(4,2,1,'nice','K1094','layered-hex',10,8),
(4,3,1,'nice','S0608','layered-hex',10,8),
(4,3,1,'ecsf','tasks:Identify, recover, extract, document and analyse digital evidence','layered-hex',10,8),
(5,1,1,'nice','S0859','privileged-session',10,7),
(5,2,1,'nice','K0817','privileged-session',10,7),
(5,3,1,'nice','T1489','privileged-session',10,7),
(5,3,1,'ecsf','skills:Manage and analyse log files','privileged-session',10,7),
(6,1,1,'nice','T1199','evidence-manifest',10,8),
(6,2,1,'nice','S0757','evidence-manifest',10,8),
(6,3,1,'nice','K1152','evidence-manifest',10,8),
(6,3,1,'ecsf','skills:Collect information while preserving its integrity','evidence-manifest',10,8),
(7,1,1,'nice','T1386','dns-sequence',10,7),
(7,2,1,'nice','K1193','dns-sequence',10,7),
(7,3,1,'nice','S0875','dns-sequence',10,7),
(7,3,1,'ecsf','skills:Identify, analyse and correlate cybersecurity events','dns-sequence',10,7),
(8,1,1,'nice','T1578','baseline-deviations',10,8),
(8,2,1,'nice','S0532','baseline-deviations',10,8),
(8,3,1,'nice','K0837','baseline-deviations',10,8),
(8,3,1,'ecsf','tasks:Assess and manage technical vulnerabilities','baseline-deviations',10,8),
(9,1,1,'nice','T1199','classified-timeline',10,8),
(9,2,1,'nice','S0859','classified-timeline',10,8),
(9,3,1,'nice','K0817','classified-timeline',10,8),
(9,3,1,'ecsf','skills:Identify, analyse and correlate cybersecurity events','classified-timeline',10,8),
(10,1,1,'nice','S0757','block-integrity',10,8),
(10,2,1,'nice','T1324','block-integrity',10,8),
(10,3,1,'nice','K1152','block-integrity',10,8),
(10,3,1,'ecsf','skills:Collect information while preserving its integrity','block-integrity',10,8),
(11,1,1,'nice','S0859','identity-anomaly',10,8),
(11,2,1,'nice','T1489','identity-anomaly',10,8),
(11,3,1,'nice','K0817','identity-anomaly',10,8),
(11,3,1,'ecsf','tasks:Document incident results analysis and incident handling actions','identity-anomaly',10,8),
(12,1,1,'nice','T1199','static-report',10,9),
(12,2,1,'nice','S0856','static-report',10,9),
(12,3,1,'nice','K0916','static-report',10,9),
(12,3,1,'ecsf','tasks:Identify, recover, extract, document and analyse digital evidence','static-report',10,9);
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
if p_action='submit' then if p_mission=1 and not rec.solved and not exists(select 1 from agc_ctf_private.foundation_stage where member_id=me and mission=1 and version=2 and stage=5) then raise exception 'Ukończ raport OP001';end if; if p_mission between 3 and 8 and not rec.solved and not exists(select 1 from agc_ctf_private.foundation_stage where member_id=me and mission=p_mission and version=1 and stage=3) then raise exception 'Ukończ trzy etapy operacji'; end if; if p_mission=2 and not rec.solved and not exists(select 1 from agc_ctf_private.foundation_stage where member_id=me and mission=2 and stage=5 and version=1) then raise exception 'Ukończ raport OP002'; end if; if p_mission in (9,10,11,12) and not exists (select 1 from agc_ctf_private.lab_state where member_id=me and mission=p_mission and stage=3) then raise exception 'Ukończ etapy analizy przed zatwierdzeniem flagi'; end if;
if rec.last_attempt>now()-interval '2 seconds' then raise exception 'Odczekaj 2 sekundy'; end if;
update agc_ctf_private.progress set last_attempt=now(),solved=solved or trim(p_answer)=code where member_id=me and mission=p_mission returning * into rec;
return jsonb_build_object('solved',rec.solved);
end if;
if p_action not in ('unlock','open') then raise exception 'Nieznana operacja'; end if;
clue:=case mode when 0 then encode(convert_to(code,'UTF8'),'hex') when 1 then encode(convert_to(code,'UTF8'),'base64') when 2 then reverse(code) when 3 then encode(convert_to(reverse(code),'UTF8'),'hex') when 4 then '2026-11-27 INFO health=ok'||chr(10)||'2026-11-27 WARN incident=confirmed evidence='||code||chr(10)||'2026-11-27 INFO health=ok' when 5 then jsonb_build_object('status','quarantined','evidence',code)::text when 6 then 'src,dst,action,payload'||chr(10)||'192.0.2.1,192.0.2.20,allow,heartbeat'||chr(10)||'192.0.2.30,192.0.2.40,deny,'||code when 7 then '[public]'||chr(10)||'debug=false'||chr(10)||'[incident]'||chr(10)||'artifact='||code when 8 then '<report><status>confirmed</status><evidence>'||code||'</evidence></report>' else 'sequence=3:'||substr(code,9)||chr(10)||'sequence=1:'||substr(code,1,4)||chr(10)||'sequence=2:'||substr(code,5,4) end;
if p_mission in (9,10,11,12) then clue:='R17_SERVER_LAB'; end if; return jsonb_build_object('mission',p_mission,'mode',mode,'case_tag',case when p_mission between 3 and 8 then substr(rec.secret,19,8) end,'signal_id',case when p_mission=2 then substr(rec.secret,9,8) end,'clue',clue,'solved',rec.solved,'balance',public.agc_coin_balance());
end $function$
;
CREATE OR REPLACE FUNCTION public.agc_ctf_lab(p_action text, p_mission integer, p_answer text DEFAULT ''::text)
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare
 me uuid:=auth.uid(); s agc_ctf_private.lab_state%rowtype;
 r agc_ctf_private.progress%rowtype; v jsonb; items jsonb:='[]'::jsonb;
 case_id text; id text; body text; source text; category text; tm text;
 checksum text; ticket text; plain text; sha text;
 rejects text:=''; ordered text:=''; sources text; timeline text;
 i int; seq int; target text; next_stage int; ok boolean; flag text;
begin
 if me is null or not exists(select 1 from auth.users u where u.id=me and not u.is_anonymous)
 then raise exception 'Zaloguj się na stałe konto'; end if;
 if p_mission not in (9,10,11,12) then raise exception 'Nieobsługiwana operacja'; end if;
 if not exists(select 1 from agc_ctf_private.operation_catalog where mission=p_mission and ready)
 then raise exception 'Operacja nie jest jeszcze dostępna'; end if;
 select * into r from agc_ctf_private.progress where member_id=me and mission=p_mission;
 if not found then raise exception 'Najpierw odblokuj operację'; end if;
 perform pg_advisory_xact_lock(hashtext(me::text||':'||p_mission::text));
 select * into s from agc_ctf_private.lab_state where member_id=me and mission=p_mission for update;
 if not found then
  if p_action <> 'state' then raise exception 'Otwórz laboratorium'; end if;
  case_id:=upper(substr(replace(gen_random_uuid()::text,'-',''),1,8));
  if p_mission=9 then
   ticket:='BLACK-ORBIT-'||case_id;
   for i in 1..24 loop
    id:='DOC-'||lpad(i::text,2,'0')||'-'||case_id;
    source:=(array['HELIX ARCHIVE','NOVA SIGNALS','VANTA CONTROL','ATLAS SOC','ORBIT RECORDS','MIRROR DISPATCH'])[1+(i-1)%6];
    category:=(array['TXT','JSON','HTML','MAIL'])[1+(i-1)%4];
    tm:='2035-04-21T08:'||lpad(((i*3+7)%55)::text,2,'0')||':00Z';
    body:='BLACK ORBIT / '||source||' / '||i::text;
    if i=16 then
     tm:='2035-04-21T08:05:00Z';
     body:='BLACK ORBIT verified incident / initial anomaly at 08:05Z. Correlation '||ticket||'.';
    elsif i=4 then
     tm:='2035-04-21T08:13:00Z';
     body:='BLACK ORBIT verified identity breach at 08:13Z. Correlation '||ticket||'.';
    elsif i=9 then
     tm:='2035-04-21T08:27:00Z';
     body:='BLACK ORBIT verified endpoint impact at 08:27Z. Decision: CONTAIN. Correlation '||ticket||'.';
    else
     body:='Unconfirmed synthetic dispatch from '||source||'. Reported event '||i||'. Ref '||id;
    end if;
    checksum:=encode(extensions.digest(convert_to(body,'UTF8'),'sha256'),'hex');
    if i%5=0 and i not in (4,9,16) then
     checksum:=encode(extensions.digest(convert_to(body||'altered','UTF8'),'sha256'),'hex');
    end if;
    items:=items||jsonb_build_array(jsonb_build_object(
     'id',id,'source',source,'format',category,'author','operator-'||((i%9)+1),
     'revision',1+i%4,'modified_at',tm,'ticket',case when i in (4,9,16) then ticket else 'UNVERIFIED-'||i end,
     'content',body,'sha256',checksum,'access','CASE-'||case_id,'filename','/documents/'||id||'.txt'));
   end loop;
   sources:='DOC-04-'||case_id||',DOC-09-'||case_id||',DOC-16-'||case_id;
   timeline:='DOC-16-'||case_id||',DOC-04-'||case_id||',DOC-09-'||case_id;
   v:=jsonb_build_object('case',case_id,'documents',items,'sources',sources,'timeline',timeline);
  elsif p_mission in (11,12) then
   seq:=1+get_byte(extensions.digest(convert_to(case_id,'UTF8'),'sha256'),0)%(case when p_mission=11 then 10 else 20 end);
   ticket:='CASE-'||case_id;
   for i in 1..(case when p_mission=11 then 60 else 20 end) loop
    id:=(case when p_mission=11 then 'AUTH-' else 'ART-' end)||lpad(i::text,2,'0')||'-'||case_id;
    if p_mission=11 then
     source:='USER-'||lpad((1+(i-1)%10)::text,2,'0');
     body:=source||' | session='||case_id||'-'||source||' | '||case when (1+(i-1)%10)=seq and i<=30 then (array['MFA_DENIED','LOGIN_NEW_DEVICE','ROLE_CHANGED'])[1+(i-1)/10] else (array['MFA_OK','LOGIN_KNOWN_DEVICE','ROLE_UNCHANGED','SESSION_REFRESH','RESOURCE_READ','LOGOUT'])[1+(i-1)/10] end||' | ip=192.0.2.'||(10+i)||' | device=SIM-'||(1+(i-1)%10)||' | region='||(case when (1+(i-1)%10)=seq and i between 11 and 30 then 'B' else 'A' end);
    else
     source:='SYNTHETIC STATIC REPORT';
     body:='NON-EXECUTABLE TRAINING TEXT | '||id||' | '||case when i=seq then 'process=sim-agent; parent=sim-loader; indicator=trace-'||case_id||'.invalid; behavior=unexpected outbound event' else 'process=sim-viewer; behavior=baseline' end||'; section=.simtext; imports=SIM_READ,SIM_LOG; format=NON_EXECUTABLE';
    end if;
    checksum:=encode(extensions.digest(convert_to(body,'UTF8'),'sha256'),'hex');
    items:=items||jsonb_build_array(jsonb_build_object('id',id,'source',source,'content',body,'sha256',checksum,'filename','/documents/'||id||'.txt','modified_at','2035-04-22T'||lpad((8+(i-1)/60)::text,2,'0')||':'||lpad(((i-1)%60)::text,2,'0')||':00Z'));
   end loop;
   if p_mission=11 then
    sources:='USER-'||lpad(seq::text,2,'0');
    timeline:='AUTH-'||lpad(seq::text,2,'0')||'-'||case_id||',AUTH-'||lpad((seq+10)::text,2,'0')||'-'||case_id||',AUTH-'||lpad((seq+20)::text,2,'0')||'-'||case_id;
   else
    sources:='ART-'||lpad(seq::text,2,'0')||'-'||case_id;
    timeline:='trace-'||case_id||'.invalid';
   end if;
   v:=jsonb_build_object('case',case_id,'documents',items,'sources',sources,'timeline',timeline);
  else
   plain:=rpad('BLACK-ORBIT|CASE='||case_id||'|2035-04-21|SOURCE=HELIX|INCIDENT=CONFIRMED|ACTION=CONTAIN|RECONSTRUCTION=AUTHORIZED|',192,'|SYNTHETIC-FORENSIC-TRACE|');
   sha:=encode(extensions.digest(convert_to(plain,'UTF8'),'sha256'),'hex');
   for i in 1..32 loop
    id:='BLK-'||lpad(i::text,2,'0')||'-'||case_id;
    seq:=case when i<=24 then i else i-24 end;
    body:=case when i<=24 then substr(plain,(i-1)*8+1,8) else substr('DECOY'||lpad(i::text,3,'0'),1,8) end;
    checksum:=encode(extensions.digest(convert_to(body,'UTF8'),'sha256'),'hex');
    if i>24 then checksum:=encode(extensions.digest(convert_to(body||':corrupt','UTF8'),'sha256'),'hex'); end if;
    items:=items||jsonb_build_array(jsonb_build_object(
     'id',id,'sequence',seq,'offset',(seq-1)*8,'bytes',8,'format','HEX',
     'data',encode(convert_to(body,'UTF8'),'hex'),'sha256',checksum,
     'captured_at','2035-04-21T08:'||lpad(((i*13+17)%60)::text,2,'0')||':00Z',
     'sort',md5(case_id||':'||i::text),'filename','/blocks/'||id||'.hex'));
    if i<=24 then ordered:=ordered||case when i>1 then ',' else '' end||id;
    else rejects:=rejects||case when i>25 then ',' else '' end||id; end if;
   end loop;
   select jsonb_agg(x order by x->>'sort') into items from jsonb_array_elements(items) x;
   v:=jsonb_build_object('case',case_id,'blocks',items,'reject',rejects,'order',ordered,
     'stream_sha256',sha,'stream_bytes',192);
  end if;
  insert into agc_ctf_private.lab_state(member_id,mission,variant) values(me,p_mission,v) on conflict do nothing;
  select * into s from agc_ctf_private.lab_state where member_id=me and mission=p_mission for update;
 end if;
 flag:='GENESIS{'||substr(r.secret,1,8+p_mission/4)||'}';
 if p_action='state' then return jsonb_build_object(
  'stage',s.stage,'case',s.variant->>'case',
  'documents',case when p_mission in (9,11,12) then s.variant->'documents' else null end,
  'blocks',case when p_mission=10 then s.variant->'blocks' else null end,
  'stream_bytes',case when p_mission=10 then s.variant->'stream_bytes' else null end,
  'stream_sha256',case when p_mission=10 then s.variant->'stream_sha256' else null end,
  'flag',case when s.stage=3 then flag else null end);
 end if;
 if p_action not in ('sources','timeline','report','integrity','reconstruct','verify')
 then raise exception 'Nieznana akcja laboratorium'; end if;
 if s.last_attempt>now()-interval '1 second' then raise exception 'Zaczekaj przed następną próbą'; end if;
 if length(p_answer)>1600 then raise exception 'Odpowiedź jest zbyt długa'; end if;
 if p_mission in (9,11,12) then
  if p_action='sources' and s.stage=0 then target:=s.variant->>'sources';next_stage:=1;
  elsif p_action='timeline' and s.stage=1 then target:=s.variant->>'timeline';next_stage:=2;
  elsif p_action='report' and s.stage=2 then target:=case when p_mission=11 then 'REVOKE' when p_mission=12 then 'ISOLATE' else 'CONTAIN' end;next_stage:=3;
  else raise exception 'Nieprawidłowy etap %',s.stage; end if;
 else
  if p_action='integrity' and s.stage=0 then target:=s.variant->>'reject';next_stage:=1;
  elsif p_action='reconstruct' and s.stage=1 then target:=s.variant->>'order';next_stage:=2;
  elsif p_action='verify' and s.stage=2 then target:=s.variant->>'stream_sha256';next_stage:=3;
  else raise exception 'Nieprawidłowy etap %',s.stage; end if;
 end if;
 if p_mission in (11,12) and p_action='report' then
 target:=target||'|'||(s.variant->>'sources')||'|'||(s.variant->>'timeline')||'|'||case when p_mission=11 then 'MFA_DENIED,LOGIN_NEW_DEVICE,ROLE_CHANGED' else 'UNEXPECTED_OUTBOUND_EVENT' end;
 end if;
 ok:=upper(regexp_replace(trim(p_answer),'[[:space:]]+','','g'))=upper(target);
 update agc_ctf_private.lab_state set stage=case when ok then next_stage else s.stage end,
 last_attempt=now() where member_id=me and mission=p_mission;
 if ok then perform agc_ctf_private.record_assessment_stage(me,p_mission,next_stage,1); end if;
 return jsonb_build_object('accepted',ok,'stage',case when ok then next_stage else s.stage end,
 'flag',case when ok and next_stage=3 then flag else null end);
end $function$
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
 where p.member_id=auth.uid() and p.mission=p_mission and p_mission between 1 and 12
 group by p.member_id,p.mission,s.stage,l.stage,p.solved
$function$
;
CREATE OR REPLACE FUNCTION public.agc_ctf_stage_catalog()
 RETURNS jsonb
 LANGUAGE sql
 STABLE SECURITY DEFINER
 SET search_path TO ''
AS $function$
 select coalesce(jsonb_agg(to_jsonb(m) order by mission,stage,framework,element_id),'[]')
 from agc_ctf_private.assessment_stage_map m
 where (mission=1 and assessment_version=2) or (mission between 2 and 12 and assessment_version=1)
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
select p_member,mission,stage,assessment_version,framework,element_id,facet,weight,difficulty,hints,reviewed,case when reviewed or cardinality(hints)>0 then 'assisted' when p_mission between 1 and 12 then 'independent' else 'unknown' end from agc_ctf_private.assessment_stage_map where mission=p_mission and stage=p_stage and assessment_version=p_version on conflict do nothing;
end $function$
;
-- Preserve evidence from already validated legacy server stages without inferring assistance.
insert into agc_ctf_private.assessment_stage_evidence(member_id,mission,stage,assessment_version,framework,element_id,facet,weight,difficulty,assistance)
select l.member_id,m.mission,m.stage,m.assessment_version,m.framework,m.element_id,m.facet,m.weight,m.difficulty,'unknown'
from agc_ctf_private.lab_state l join agc_ctf_private.assessment_stage_map m on m.mission=l.mission and m.stage<=l.stage
where l.mission between 9 and 12 and m.assessment_version=1 on conflict do nothing;
