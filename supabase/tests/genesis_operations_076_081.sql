begin;
do $test$
declare u uuid:=gen_random_uuid(); m int; i int; j int; v jsonb; f jsonb; payload jsonb; a text[]; flag text; blocked boolean; secret text; base int; spent int; cumulative jsonb;
begin
 insert into auth.users(id,is_anonymous) values(u,false);
 perform set_config('request.jwt.claim.sub',u::text,true);
 perform set_config('request.jwt.claims',jsonb_build_object('sub',u,'role','authenticated')::text,true);
 insert into public.agc_coin_ledger(member_id,amount,reason,request_id) values(u,10000,'rollback console lab test',gen_random_uuid());
 insert into agc_ctf_private.mode_pass(member_id,mode,expires_at) values(u,'single',now()+interval '1 month');
 blocked:=false;begin perform public.agc_ctf('unlock',76);exception when others then if sqlerrm='Ukończ poprzednią misję' then blocked:=true;else raise;end if;end;
 if not blocked then raise exception 'prerequisite';end if;
 insert into agc_ctf_private.progress(member_id,mission,secret,solved) values(u,75,replace(gen_random_uuid()::text,'-',''),true);
 if (public.agc_ctf('status',1)->>'available_missions')::int<81 then raise exception 'Missing missions in status';end if;
 for m in 76..81 loop
  v:=public.agc_ctf('unlock',m); f:=v->'files';
  select p.secret into strict secret from agc_ctf_private.progress p where p.member_id=u and p.mission=m;
  payload:=agc_ctf_private.console_case(m,secret);
  a:=array(select jsonb_array_elements_text(payload->'answers'));
  if f is distinct from payload->'files' or v ? 'answers' or v::text like '%GENESIS{%' then raise exception 'initial evidence leakage';end if;
  if public.agc_ctf('open',m)->'files' is distinct from f then raise exception 'resume mismatch';end if;
  v:=public.agc_ctf_operation_stage(m,'state',0,'');
  if coalesce(v->'stageFiles','{}'::jsonb)<>'{}'::jsonb or v->>'flag' is not null then raise exception 'early stage files';end if;
  blocked:=false;begin perform public.agc_ctf('submit',m,'x');exception when others then if sqlerrm like 'Ukończ wymagane%' then blocked:=true;else raise;end if;end;
  if not blocked then raise exception 'early flag';end if;
  for j in 1..4 loop
   if nullif(public.agc_ctf_help(m,'hint'||j)->>'text','') is null then raise exception 'empty hint';end if;
  end loop;
  cumulative:='{}'::jsonb;
  for i in 1..4 loop
   v:=public.agc_ctf_operation_stage(m,'answer',i-1,'incorrect');
   if (v->>'accepted')::bool or (v->>'stage')::int<>i-1 then raise exception 'wrong answer advanced';end if;
   v:=public.agc_ctf_operation_stage(m,'answer',i-1,a[i]);
   if not coalesce((v->>'accepted')::bool,false) or (v->>'stage')::int<>i then raise exception 'OP% stage%',m,i;end if;
   if i<4 then cumulative:=cumulative||(payload->('stage'||(i+1)));end if;
   if v->'stageFiles' is distinct from cumulative then raise exception 'OP% stage% evidence',m,i;end if;
   if i<4 and v->>'flag' is not null then raise exception 'early flag';end if;
   if v->'stageFiles' is distinct from public.agc_ctf_operation_stage(m,'state',i,'')->'stageFiles' then raise exception 'unstable evidence';end if;
   if (public.agc_ctf_operation_stage(m,'answer',i-1,a[i])->>'accepted')::bool then raise exception 'replay';end if;
  end loop;
  flag:=v->>'flag';
  if flag is null or not (public.agc_ctf('submit',m,flag)->>'solved')::bool then raise exception 'flag';end if;
  v:=public.agc_ctf_foundation_report(m);
  if (v->>'nice')::int<>(array[10,9,9,5,4,4])[m-75] or (v->>'ecsf')::int<>(array[3,4,3,2,2,2])[m-75] then raise exception 'OP% competency report %',m,v;end if;
  select difficulty*100 into base from agc_ctf_private.operation_catalog where mission=m;
  select coalesce(sum(points),0) into spent from agc_ctf_private.campaign_score_ledger where member_id=u and mission=m;
  if spent<>base-4*ceil((base/5)*0.3) then raise exception 'OP% score %, base %',m,spent,base;end if;
 end loop;
 if has_function_privilege('authenticated','agc_ctf_private.field_case(integer,text)','execute') or has_function_privilege('authenticated','agc_ctf_private.forensic_evidence_case(integer,text)','execute') then raise exception 'private access';end if;
end $test$;
do $unique_source$
declare i int; p jsonb; lines text; wanted text; cnt int; actual text;
begin
 for i in 1..512 loop
  p:=agc_ctf_private.field_case(79,'release-unique-'||i);
  lines:=p->'files'->>'/evidence/1-records.txt';
  wanted:=substring(p->'files'->>'/evidence/1-reference.txt' from 'SN-[0-9]+');
  select count(*),min(split_part(line,' | ',1)) into cnt,actual
  from regexp_split_to_table(lines,chr(10)) line
  where split_part(line,' | ',2)='RO' and split_part(line,' | ',3)=wanted;
  if cnt<>1 or actual is distinct from p->'answers'->>0 then raise exception 'OP079 ambiguous source fixture %',i;end if;
 end loop;
end $unique_source$;
rollback;
