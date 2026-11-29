begin;
do $test$
declare
 u uuid:=gen_random_uuid(); m integer; idx integer; st jsonb; v jsonb; report jsonb; doc jsonb;
 ans text[]; actions text[]; tag text; flag text; clue text; decision text; found_gate boolean;
begin
 insert into auth.users(id,is_anonymous) values(u,false);
 perform set_config('request.jwt.claim.sub',u::text,true);
 perform set_config('request.jwt.claims',jsonb_build_object('sub',u,'role','authenticated')::text,true);
 insert into public.agc_coin_ledger(member_id,amount,reason,request_id) values(u,150,'rollback test',gen_random_uuid());
 insert into agc_ctf_private.progress(member_id,mission,secret,solved) values(u,2,replace(gen_random_uuid()::text,'-',''),true);
 for m in 3..12 loop
  v:=public.agc_ctf('unlock',m);
  tag:=v->>'case_tag';clue:=v->>'clue';
  select 'GENESIS{'||substr(secret,1,8+m/4)||'}' into strict flag from agc_ctf_private.progress where member_id=u and mission=m;
  found_gate:=false;
  begin perform public.agc_ctf('submit',m,flag); exception when others then if sqlerrm like 'Ukończ%' then found_gate:=true;else raise;end if;end;
  if not found_gate then raise exception 'early flag OP%',m;end if;
  for idx in 1..4 loop perform public.agc_ctf_help(m,'hint'||idx);perform public.agc_ctf_help(m,'hint'||idx);end loop;
  if m<=8 then
   perform public.agc_ctf_operation_stage(m,'state',0);
   case m
    when 3,4 then ans:=array[tag||'-x',clue,case when m=3 then 'REVERSE' else 'HEX+REVERSE' end||'|'||flag];
    when 5 then ans:=array['REQ-'||tag,'identity,proxy,endpoint','usr-'||(100+(3+get_byte(decode(tag,'hex'),0)%7)%5)||'|REQ-'||tag||'|CONTAIN'];
    when 6 then ans:=array['DOC-'||tag,encode(sha256(convert_to(clue,'UTF8')),'hex'),'DOC-'||tag||'|'||(clue::jsonb->>'evidence')||'|PRESERVE'];
    when 7 then ans:=array['F-'||tag,'192.0.2.45|198.51.100.77|DNS','F-'||tag||'|'||flag];
    when 8 then ans:=array['CHK-001,CHK-003,CHK-005,CHK-009','/srv/genesis/keys.env|0644|0600','GCW-'||tag||'|'||flag||'|REMEDIATE'];
   end case;
  else
   st:=public.agc_ctf_lab('state',m);
   actions:=array['sources','timeline','report'];
   if m=9 then
    select array[string_agg(x->>'id',',' order by x->>'id'),string_agg(x->>'id',',' order by x->>'modified_at'),'CONTAIN'] into ans
    from jsonb_array_elements(st->'documents') x where x->>'ticket' like 'BLACK-ORBIT-%' and encode(sha256(convert_to(x->>'content','UTF8')),'hex')=x->>'sha256';
   elsif m=10 then
    actions:=array['integrity','reconstruct','verify'];
    with blocks as (select x, decode(x->>'data','hex') b from jsonb_array_elements(st->'blocks') x), verified as (select *, encode(sha256(b),'hex')=x->>'sha256' good from blocks)
    select array[string_agg(x->>'id',',' order by x->>'id') filter(where not good),string_agg(x->>'id',',' order by (x->>'offset')::int) filter(where good),encode(sha256(string_agg(b,''::bytea order by (x->>'offset')::int) filter(where good)),'hex')] into ans from verified;
   elsif m=11 then
    select array[min(x->>'source'),string_agg(x->>'id',',' order by x->>'modified_at')] into ans from jsonb_array_elements(st->'documents') x where x->>'content' ~ 'MFA_DENIED|LOGIN_NEW_DEVICE|ROLE_CHANGED';
    ans:=ans||array['REVOKE|'||ans[1]||'|'||ans[2]||'|MFA_DENIED,LOGIN_NEW_DEVICE,ROLE_CHANGED'];
   else
    select x into strict doc from jsonb_array_elements(st->'documents') x where x->>'content' like '%unexpected outbound event%';
    ans:=array[doc->>'id',substring(doc->>'content' from 'indicator=([^;]+)')];
    ans:=ans||array['ISOLATE|'||ans[1]||'|'||ans[2]||'|UNEXPECTED_OUTBOUND_EVENT'];
   end if;
  end if;
  for idx in 1..3 loop
   if m<=8 then
    v:=public.agc_ctf_operation_stage(m,'answer',idx-1,'incorrect');if (v->>'accepted')::boolean then raise exception 'false positive';end if;
    v:=public.agc_ctf_operation_stage(m,'answer',idx-1,ans[idx]);
   else
    v:=public.agc_ctf_lab(actions[idx],m,'incorrect');if (v->>'accepted')::boolean then raise exception 'false positive';end if;
    -- One transaction uses one PostgreSQL now(). Reset only the disposable account's throttle between simulated requests.
    update agc_ctf_private.lab_state set last_attempt=null where member_id=u and mission=m;
    v:=public.agc_ctf_lab(actions[idx],m,ans[idx]);
    update agc_ctf_private.lab_state set last_attempt=null where member_id=u and mission=m;
   end if;
   if not coalesce((v->>'accepted')::bool,false) or (v->>'stage')::int<>idx then raise exception 'OP% step %',m,idx;end if;
   if m<=8 and (public.agc_ctf_operation_stage(m,'answer',idx-1,ans[idx])->>'accepted')::bool then raise exception 'replay';end if;
  end loop;
  if not (public.agc_ctf('submit',m,flag)->>'solved')::bool then raise exception 'flag OP%',m;end if;
  report:=public.agc_ctf_foundation_report(m);
  if (report->>'stage')::int<>3 or (report->>'nice')::int<>3 or (report->>'ecsf')::int<>1 or (report->>'hints')::int<>4 then raise exception 'report OP% %',m,report;end if;
  if position(flag in public.agc_ctf_help(m,'review')->>'text')=0 then raise exception 'review OP%',m;end if;
 end loop;
 if public.agc_coin_balance()<>20 then raise exception 'wrong balance %',public.agc_coin_balance(); end if;
 if has_function_privilege('anon','public.agc_ctf_operation_stage(integer,text,integer,text)','execute') then raise exception 'anonymous access';end if;
 if exists(select 1 from agc_ctf_private.assessment_stage_evidence where member_id=u and assistance<>'assisted') then raise exception 'assistance attribution';end if;
end $test$;
rollback;
