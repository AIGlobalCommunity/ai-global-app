begin;
do $test$
declare u uuid:=gen_random_uuid(); m int; i int; j int; v jsonb; f jsonb; a text[]; cols text[]; line text; id text; h text; flag text; blocked boolean;
begin
 insert into auth.users(id,is_anonymous) values(u,false);
 perform set_config('request.jwt.claim.sub',u::text,true);
 perform set_config('request.jwt.claims',jsonb_build_object('sub',u,'role','authenticated')::text,true);
 insert into public.agc_coin_ledger(member_id,amount,reason,request_id) values(u,80,'rollback test',gen_random_uuid());
 blocked:=false;begin perform public.agc_ctf('unlock',23);exception when others then if sqlerrm='Ukończ poprzednią misję' then blocked:=true;else raise;end if;end;
 if not blocked then raise exception 'prerequisite';end if;
 insert into agc_ctf_private.progress(member_id,mission,secret,solved) values(u,22,replace(gen_random_uuid()::text,'-',''),true);
 for m in 23..25 loop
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
  if m=23 then
   with rows as (select split_part(x,' ',1) k,translate(split_part(x,' ',2),'.X','01') v from regexp_split_to_table(f->>'/evidence/frame.txt',chr(10)) x where x not like 'FRAME%'),
   bits as (select max(rows.v) filter(where k='A') a,max(rows.v) filter(where k='B') b,max(rows.v) filter(where k='P') p from rows)
   select array[bits.a||b,bits.a::bit(8)::int||'|'||b::bit(8)::int,substring(f->>'/evidence/frame.txt' from 'FRAME ([A-F0-9]+)')||'|'||chr(bits.a::bit(8)::int)||chr(b::bit(8)::int)||'|'||case when (bits.a::bit(8)#b::bit(8))=p::bit(8) then 'VALID' else 'HOLD' end] into strict a from bits;
  elsif m=24 then
   with scores as(select string_to_array(x,',')::int[] c from regexp_split_to_table(f->>'/evidence/validation.csv',chr(10)) x where x not like 'prog%'),
   policy as(select substring(f->>'/evidence/mandate.txt' from 'Próba ([A-F0-9]+)') tag,substring(f->>'/evidence/mandate.txt' from 'maksymalnie ([0-9]+)')::int cap)
   select array[c[1]::text,c[2]||'|'||c[3]||'|'||c[4],tag||'|'||c[1]||'|'||(cap-c[3])||'|PILOT'] into strict a from scores,policy where c[3]<=cap order by c[2] desc limit 1;
  else
   with events as(select split_part(x,' ',1) k,substring(x from 'm=([0-9]+)')::int event_min,substring(x from 'zasób=(RLY-[A-F0-9]+)') asset from regexp_split_to_table(f->>'/evidence/dispatch.txt',chr(10)) x where x like '%zasób=RLY-%')
   select array[string_agg(k,',' order by event_min),min(asset)||'|'||(max(event_min)-min(event_min))||'|CONTAINED',min(asset)||'|SRE|VERIFY_RESTORE'] into strict a from events;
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
 if has_schema_privilege('authenticated','agc_ctf_private','usage') or has_function_privilege('authenticated','agc_ctf_private.finale_case(integer,text)','execute') then raise exception 'private access';end if;
end $test$;
rollback;
