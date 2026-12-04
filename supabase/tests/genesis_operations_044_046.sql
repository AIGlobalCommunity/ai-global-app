begin;
do $test$
declare u uuid:=gen_random_uuid(); m int; i int; j int; v jsonb; f jsonb; payload jsonb; a text[]; flag text; blocked boolean; secret text;
begin
 insert into auth.users(id,is_anonymous) values(u,false);
 perform set_config('request.jwt.claim.sub',u::text,true);
 perform set_config('request.jwt.claims',jsonb_build_object('sub',u,'role','authenticated')::text,true);
 insert into public.agc_coin_ledger(member_id,amount,reason,request_id) values(u,100,'rollback console lab test',gen_random_uuid());
 insert into agc_ctf_private.mode_pass(member_id,mode,expires_at) values(u,'single',now()+interval '1 month');
 blocked:=false;begin perform public.agc_ctf('unlock',44);exception when others then if sqlerrm='Ukończ poprzednią misję' then blocked:=true;else raise;end if;end;
 if not blocked then raise exception 'prerequisite';end if;
 insert into agc_ctf_private.progress(member_id,mission,secret,solved) values(u,43,replace(gen_random_uuid()::text,'-',''),true);
 for m in 44..46 loop
  v:=public.agc_ctf('unlock',m); f:=v->'files';
  select p.secret into strict secret from agc_ctf_private.progress p where p.member_id=u and p.mission=m;
  payload:=agc_ctf_private.console_case(m,secret);
  a:=array(select jsonb_array_elements_text(payload->'answers'));
  if f is distinct from payload->'files' or v ? 'answers' or v::text like '%GENESIS{%' then raise exception 'initial evidence leakage';end if;
  if public.agc_ctf('open',m)->'files' is distinct from f then raise exception 'resume mismatch';end if;
  v:=public.agc_ctf_operation_stage(m,'state',0,'');
  if v->>'stageFiles' is not null or v->>'flag' is not null then raise exception 'early stage files';end if;
  blocked:=false;begin perform public.agc_ctf('submit',m,'x');exception when others then if sqlerrm like 'Ukończ trzy%' then blocked:=true;else raise;end if;end;
  if not blocked then raise exception 'early flag';end if;
  for j in 1..4 loop
   if nullif(public.agc_ctf_help(m,'hint'||j)->>'text','') is null then raise exception 'empty hint';end if;
  end loop;
  for i in 1..3 loop
   v:=public.agc_ctf_operation_stage(m,'answer',i-1,'incorrect');
   if (v->>'accepted')::bool or (v->>'stage')::int<>i-1 then raise exception 'wrong answer advanced';end if;
   v:=public.agc_ctf_operation_stage(m,'answer',i-1,a[i]);
   if not coalesce((v->>'accepted')::bool,false) or (v->>'stage')::int<>i then raise exception 'OP% stage%',m,i;end if;
   if i=1 and v->'stageFiles' is distinct from payload->'stage2' then raise exception 'stage2 leakage';end if;
   if i=2 and v->'stageFiles' is distinct from ((payload->'stage2')||(payload->'stage3')) then raise exception 'stage3 evidence';end if;
   if i<3 and v->>'flag' is not null then raise exception 'early flag';end if;
   if v->'stageFiles' is distinct from public.agc_ctf_operation_stage(m,'state',i,'')->'stageFiles' then raise exception 'unstable evidence';end if;
   if (public.agc_ctf_operation_stage(m,'answer',i-1,a[i])->>'accepted')::bool then raise exception 'replay';end if;
  end loop;
  flag:=v->>'flag';
  if flag is null or not (public.agc_ctf('submit',m,flag)->>'solved')::bool then raise exception 'flag';end if;
  v:=public.agc_ctf_foundation_report(m);
  if (v->>'nice')::int<>(case when m=46 then 4 else 3 end) or (v->>'ecsf')::int<>1 then raise exception 'competency report %',v;end if;
 end loop;
 if has_function_privilege('authenticated','agc_ctf_private.console_case(integer,text)','execute') then raise exception 'private access';end if;
end $test$;
rollback;
