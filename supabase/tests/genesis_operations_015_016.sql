begin;
do $test$
declare u uuid:=gen_random_uuid(); m int; i int; j int; v jsonb; f jsonb; a text[]; cols text[]; line text; id text; h text; flag text; blocked boolean;
begin
 insert into auth.users(id,is_anonymous) values(u,false);
 perform set_config('request.jwt.claim.sub',u::text,true);
 perform set_config('request.jwt.claims',jsonb_build_object('sub',u,'role','authenticated')::text,true);
 insert into public.agc_coin_ledger(member_id,amount,reason,request_id) values(u,50,'rollback test',gen_random_uuid());
 blocked:=false;begin perform public.agc_ctf('unlock',15);exception when others then if sqlerrm='Ukończ poprzednią misję' then blocked:=true;else raise;end if;end;
 if not blocked then raise exception 'prerequisite';end if;
 insert into agc_ctf_private.progress(member_id,mission,secret,solved) values(u,14,replace(gen_random_uuid()::text,'-',''),true);
 for m in 15..16 loop
  v:=public.agc_ctf('unlock',m); f:=v->'files';
  if f is null or v::text like '%GENESIS{%' or v->>'clue' is not null then raise exception 'case payload';end if;
  if (public.agc_ctf('open',m)->'files') is distinct from f then raise exception 'resume mismatch';end if;
  blocked:=false;begin perform public.agc_ctf('submit',m,'x');exception when others then if sqlerrm like 'Ukończ trzy%' then blocked:=true;else raise;end if;end;
  if not blocked then raise exception 'early flag';end if;
  blocked:=false;begin perform public.agc_ctf_help(m,'review');exception when others then if sqlerrm like 'Omówienie dostępne%' then blocked:=true;else raise;end if;end;
  if not blocked then raise exception 'early review';end if;
  for j in 1..4 loop
   v:=public.agc_ctf_help(m,'hint'||j); if nullif(v->>'text','') is null then raise exception 'empty hint';end if;
   perform public.agc_ctf_help(m,'hint'||j);
  end loop;
  id:=null;
  if m=15 then
    with acl as (select string_to_array(x,',') c from regexp_split_to_table(f->>'/evidence/acl.csv',chr(10)) x),
    exceptions as (select string_to_array(x,',') c from regexp_split_to_table(f->>'/evidence/exceptions.csv',chr(10)) x)
    select array[g.c[1],g.c[2]||'|'||g.c[4]||'|READ',g.c[1]||'|'||e.c[2]||'|REVOKE_EXPORT'] into strict a
    from acl g join exceptions e on g.c[1]=e.c[1] where g.c[3]='READER' and g.c[4]='EXPORT' and e.c[2]<>'ACTIVE';
  else
    with events as (select string_to_array(x,',') c from regexp_split_to_table(f->>'/evidence/events.csv',chr(10)) x where x not like 'event,%'),
    clocks as (select string_to_array(x,',') c from regexp_split_to_table(f->>'/evidence/clocks.csv',chr(10)) x where x not like 'source,%'),
    normalized as (select e.c[4] trace,e.c[1] eid,e.c[3]::int-k.c[2]::int utc from events e join clocks k on e.c[2]=k.c[1] where e.c[4] in (select c[4] from events where c[5]='INTEGRITY_ALERT'))
    select array[trace,string_agg(eid,',' order by utc),trace||'|'||min(utc)||'|'||max(utc)||'|'||(max(utc)-min(utc))] into strict a from normalized group by trace;
  end if;
  for i in 1..3 loop
   v:=public.agc_ctf_operation_stage(m,'answer',i-1,'incorrect'); if (v->>'accepted')::bool or v->>'flag' is not null then raise exception 'wrong answer'; end if;
   v:=public.agc_ctf_operation_stage(m,'answer',i-1,a[i]);if not coalesce((v->>'accepted')::bool,false) then raise exception 'OP% stage%',m,i;end if;
   if i<3 and v->>'flag' is not null then raise exception 'early disclosure';end if;
   if (public.agc_ctf_operation_stage(m,'answer',i-1,a[i])->>'accepted')::bool then raise exception 'replay';end if;
  end loop;
  flag:=v->>'flag';
  if flag is null or not (public.agc_ctf('submit',m,flag)->>'solved')::bool then raise exception 'flag';end if;
  v:=public.agc_ctf_foundation_report(m);
  if v<>jsonb_build_object('solved',true,'stage',3,'nice',3,'ecsf',1,'hints',4) then raise exception 'report %',v;end if;
  if position(a[3] in public.agc_ctf_help(m,'review')->>'text')=0 then raise exception 'review';end if;
 end loop;
 if public.agc_coin_balance()<>8 then raise exception 'balance';end if;
 if has_schema_privilege('authenticated','agc_ctf_private','usage') or has_function_privilege('authenticated','agc_ctf_private.audit_case(integer,text)','execute') then raise exception 'private access';end if;
end $test$;
rollback;
