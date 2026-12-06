begin;
do $test$
declare u uuid:=gen_random_uuid(); m int; i int; j int; v jsonb; f jsonb; payload jsonb; a text[]; flag text; blocked boolean; secret text; base int; spent int; cumulative jsonb;
begin
 insert into auth.users(id,is_anonymous) values(u,false);
 perform set_config('request.jwt.claim.sub',u::text,true);
 perform set_config('request.jwt.claims',jsonb_build_object('sub',u,'role','authenticated')::text,true);
 insert into public.agc_coin_ledger(member_id,amount,reason,request_id) values(u,10000,'rollback console lab test',gen_random_uuid());
 insert into agc_ctf_private.mode_pass(member_id,mode,expires_at) values(u,'single',now()+interval '1 month');
 blocked:=false;begin perform public.agc_ctf('unlock',91);exception when others then if sqlerrm='Ukończ poprzednią misję' then blocked:=true;else raise;end if;end;
 if not blocked then raise exception 'prerequisite';end if;
 insert into agc_ctf_private.progress(member_id,mission,secret,solved) values(u,90,replace(gen_random_uuid()::text,'-',''),true);
 if (public.agc_ctf('status',1)->>'available_missions')::int<93 then raise exception 'Missing missions in status';end if;
 for m in 91..93 loop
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
   if nullif(public.agc_ctf_help(m,'hint'||j)->>'text','') is null then raise exception 'OP% empty hint %',m,j;end if;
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
  if (v->>'nice')::int<>(array[6,6,7])[m-90] or (v->>'ecsf')::int<>(array[4,3,3])[m-90] then raise exception 'OP% competency report %',m,v;end if;
  select difficulty*100 into base from agc_ctf_private.operation_catalog where mission=m;
  select coalesce(sum(points),0) into spent from agc_ctf_private.campaign_score_ledger where member_id=u and mission=m;
  if spent<>base-4*ceil((base/5)*0.3) then raise exception 'OP% score %, base %',m,spent,base;end if;
 end loop;
 if has_function_privilege('authenticated','agc_ctf_private.field_sim_case(integer,text)','execute') or has_function_privilege('authenticated','agc_ctf_private.forensic_evidence_case(integer,text)','execute') then raise exception 'private access';end if;
end $test$;
do $variants$
declare i int; p jsonb; board jsonb; parts text[]; picked text; risk int; a_count int:=0; b_count int:=0; binding int:=0;
begin
 for i in 1..256 loop
  p:=agc_ctf_private.field_sim_case(91,'acceptance-'||i);
  board:=(p->'files'->>'/evidence/field-1.json')::jsonb;
  select string_agg(c->>'id',',' order by c->>'id') into picked from jsonb_array_elements(board->'cards') c where c->>'zone'=board->>'zone' and c->>'asset'=board->>'scope';
  parts:=string_to_array(p->'answers'->>0,'|');
  if picked is distinct from parts[2] or not exists(select 1 from jsonb_array_elements(board->'cards') c where c->>'zone'<>board->>'zone' and c->>'asset'=board->>'scope') or not exists(select 1 from jsonb_array_elements(board->'cards') c where c->>'zone'=board->>'zone' and c->>'asset'<>board->>'scope') then raise exception 'OP091 scope %',i;end if;
  p:=agc_ctf_private.field_sim_case(92,'acceptance-'||i);
  board:=(p->'stage2'->>'/evidence/field-2.json')::jsonb;
  select c->>'id',(c->>'likelihood')::int*(c->>'impact')::int into strict picked,risk
   from jsonb_array_elements(board->'cards') c
   where ((c->>'likelihood')::int*(c->>'impact')::int)<=(board->>'limit')::int
   order by (c->>'cost')::int,c->>'id' limit 1;
  parts:=string_to_array(p->'answers'->>1,'|');
  if picked is distinct from parts[2] or risk::text is distinct from parts[3] then raise exception 'OP092 decision %',i;end if;
  if picked=board->'cards'->0->>'id' then a_count:=a_count+1; else b_count:=b_count+1;end if;
  if exists(select from jsonb_array_elements(board->'cards') c where c->>'name'<>'Kontrola C' and (c->>'likelihood')::int*(c->>'impact')::int>(board->>'limit')::int) then binding:=binding+1;end if;
  p:=agc_ctf_private.field_sim_case(93,'acceptance-'||i);
  board:=(p->'files'->>'/evidence/field-1.json')::jsonb;
  select c->>'port' into strict picked from jsonb_array_elements(board->'cards') c where c->>'bank'='SOURCE' and c->>'serial'=board->>'sourceSerial';
  parts:=string_to_array(p->'answers'->>0,'|');
  if picked is distinct from parts[2] then raise exception 'OP093 source %',i;end if;
  select c->>'port' into strict picked from jsonb_array_elements(board->'cards') c where c->>'bank'='TARGET' and (c->>'authorised')::boolean and (c->>'capacity')::int >= (board->>'sourceCapacity')::int;
  if picked is distinct from parts[3] or parts[4]<>'RO' then raise exception 'OP093 target %',i;end if;
 end loop;
 if a_count=0 or b_count=0 or binding=0 then raise exception 'Insufficient OP092 diversity %, %, %',a_count,b_count,binding;end if;
end $variants$;
rollback;
