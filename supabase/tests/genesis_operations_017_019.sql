begin;
do $test$
declare u uuid:=gen_random_uuid(); m int; i int; j int; v jsonb; f jsonb; a text[]; cols text[]; line text; id text; h text; flag text; blocked boolean;
begin
 insert into auth.users(id,is_anonymous) values(u,false);
 perform set_config('request.jwt.claim.sub',u::text,true);
 perform set_config('request.jwt.claims',jsonb_build_object('sub',u,'role','authenticated')::text,true);
 insert into public.agc_coin_ledger(member_id,amount,reason,request_id) values(u,80,'rollback test',gen_random_uuid());
 blocked:=false;begin perform public.agc_ctf('unlock',17);exception when others then if sqlerrm='Ukończ poprzednią misję' then blocked:=true;else raise;end if;end;
 if not blocked then raise exception 'prerequisite';end if;
 insert into agc_ctf_private.progress(member_id,mission,secret,solved) values(u,16,replace(gen_random_uuid()::text,'-',''),true);
 for m in 17..19 loop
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
  if m=17 then
    with assets as (select string_to_array(x,',') c from regexp_split_to_table(f->>'/evidence/retention.csv',chr(10)) x where x not like 'id,%'), waivers as (select string_to_array(x,',') c from regexp_split_to_table(f->>'/evidence/waivers.csv',chr(10)) x), requirements as(select c,case c[2] when 'AUTH' then 90 else 30 end min_days from assets)
    select array[r.c[1],r.c[2]||'|'||r.c[3]||'|'||min_days,r.c[1]||'|'||(min_days-r.c[3]::int)||'|EXTEND'] into strict a from requirements r join waivers w on w.c[1]=r.c[1] where w.c[2]<>'ACTIVE' and r.c[3]::int<min_days;
  elsif m=18 then
    with certs as(select string_to_array(x,',') c from regexp_split_to_table(f->>'/evidence/certificates.csv',chr(10)) x where x not like 'id,%'), dep as(select string_to_array(x,',') c from regexp_split_to_table(f->>'/evidence/deployments.csv',chr(10)) x)
    select array[r.c[1],r.c[2]||'|'||r.c[3]||'|'||d.c[3],r.c[1]||'|'||d.c[4]||'|RENEW'] into strict a from certs r join dep d on r.c[1]=d.c[1] where r.c[3]::int<=14 and d.c[2]='LIVE' and d.c[3]<>'READY';
  else
    with catalog as(select string_to_array(x,',') c from regexp_split_to_table(f->>'/evidence/manifest.csv',chr(10)) x), hashes as(select c,encode(sha256(convert_to(f->>('/evidence/'||c[1]||'.txt'),'UTF8')),'hex') digest from catalog where c[2]='SEALED')
    select array[c[1],digest,c[1]||'|'||c[3]||'|QUARANTINE_COPY'] into strict a from hashes where digest<>c[3];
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
 if has_schema_privilege('authenticated','agc_ctf_private','usage') or has_function_privilege('authenticated','agc_ctf_private.assurance_case(integer,text)','execute') then raise exception 'private access';end if;
end $test$;
rollback;
