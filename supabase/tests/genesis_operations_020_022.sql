begin;
do $test$
declare u uuid:=gen_random_uuid(); m int; i int; j int; v jsonb; f jsonb; a text[]; cols text[]; line text; id text; h text; flag text; blocked boolean;
begin
 insert into auth.users(id,is_anonymous) values(u,false);
 perform set_config('request.jwt.claim.sub',u::text,true);
 perform set_config('request.jwt.claims',jsonb_build_object('sub',u,'role','authenticated')::text,true);
 insert into public.agc_coin_ledger(member_id,amount,reason,request_id) values(u,80,'rollback test',gen_random_uuid());
 blocked:=false;begin perform public.agc_ctf('unlock',20);exception when others then if sqlerrm='Ukończ poprzednią misję' then blocked:=true;else raise;end if;end;
 if not blocked then raise exception 'prerequisite';end if;
 insert into agc_ctf_private.progress(member_id,mission,secret,solved) values(u,19,replace(gen_random_uuid()::text,'-',''),true);
 for m in 20..22 loop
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
  if m=20 then
    with hb as(select string_to_array(x,',') c from regexp_split_to_table(f->>'/evidence/heartbeats.csv',chr(10)) x where x not like 'sensor,%'),
    windows as(select string_to_array(x,',') c from regexp_split_to_table(f->>'/evidence/windows.csv',chr(10)) x where x not like 'sensor,%'),
    observed as(select substring(f->>'/evidence/policy.txt' from 'minute = ([0-9]+)')::int n)
    select array[h.c[1],h.c[2]||'|'||n||'|'||h.c[3],h.c[1]||'|'||(n-h.c[2]::int-h.c[3]::int)||'|ESCALATE'] into strict a from hb h join windows w on h.c[1]=w.c[1] cross join observed where n-h.c[2]::int>h.c[3]::int and n not between w.c[2]::int and w.c[3]::int;
  elsif m=21 then
    with grants as(select string_to_array(x,',') c from regexp_split_to_table(f->>'/evidence/grants.csv',chr(10)) x),
    services as(select string_to_array(x,',') c from regexp_split_to_table(f->>'/evidence/services.csv',chr(10)) x)
    select array[g.c[1],s.c[1]||'|'||s.c[3]||'|'||s.c[4],g.c[1]||'|'||g.c[4]||'|REVOKE_GRANT'] into strict a from grants g join services s on g.c[2]=s.c[1] where g.c[3]='ACTIVE' and s.c[2]='RETIRED' and s.c[4]<>'APPROVED';
  else
    with trials as(select string_to_array(x,',') c from regexp_split_to_table(f->>'/evidence/trials.csv',chr(10)) x where x not like 'plan,%'),
    replicas as(select string_to_array(x,',') c from regexp_split_to_table(f->>'/evidence/replicas.csv',chr(10)) x),
    quorum as(select c[1] plan,string_agg(distinct c[2],',' order by c[2]) zones from replicas where c[3]='PASS' and c[2]<>'PRIMARY' group by c[1] having count(distinct c[2])>=2)
    select array[q.plan,q.zones,q.plan||'|'||t.c[2]||'|'||(30-t.c[2]::int)||'|ACTIVATE'] into strict a from quorum q join trials t on q.plan=t.c[1] where t.c[2]::int<=30 order by t.c[2]::int limit 1;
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
 if public.agc_coin_balance()<>17 then raise exception 'balance';end if;
 if has_schema_privilege('authenticated','agc_ctf_private','usage') or has_function_privilege('authenticated','agc_ctf_private.continuity_case(integer,text)','execute') then raise exception 'private access';end if;
end $test$;
rollback;
