begin;
do $test$
declare u uuid:=gen_random_uuid(); m int; i int; j int; v jsonb; f jsonb; a text[]; cols text[]; line text; id text; h text; flag text; blocked boolean;
begin
 insert into auth.users(id,is_anonymous) values(u,false);
 perform set_config('request.jwt.claim.sub',u::text,true);
 perform set_config('request.jwt.claims',jsonb_build_object('sub',u,'role','authenticated')::text,true);
 insert into public.agc_coin_ledger(member_id,amount,reason,request_id) values(u,80,'rollback test',gen_random_uuid());
 blocked:=false;begin perform public.agc_ctf('unlock',26);exception when others then if sqlerrm='Ukończ poprzednią misję' then blocked:=true;else raise;end if;end;
 if not blocked then raise exception 'prerequisite';end if;
 insert into agc_ctf_private.progress(member_id,mission,secret,solved) values(u,25,replace(gen_random_uuid()::text,'-',''),true);
 for m in 26..28 loop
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
  if m=26 then
   line:=f->>'/evidence/topologia.txt'; h:=f->>'/evidence/okno.txt';
   cols:=string_to_array(split_part(line,chr(10),3),' → ');
   a:=array[cols[3],cols[2]||'|'||split_part(split_part(line,chr(10),2),' → ',2),substring(h from 'tor ([AB])')||'|'||substring(h from '(AUX-[0-9A-F]+)')||'|ROZDZIEL'];
  elsif m=27 then
   with recursive samples as(select string_to_array(x,',')::integer[] c from regexp_split_to_table(f->>'/evidence/pomiary.csv',chr(10)) x where x not like 'okno%'), queue(idx,n) as(values(0,0) union all select idx+1,greatest(0,n+c[2]-c[3]) from queue join samples on c[1]=idx+1), stats as(select max(n) peak,string_agg(n::text,'|' order by idx) sequence from queue where idx>0), sizing as(select *,peak+substring(f->>'/evidence/warunki.txt' from 'dodaj ([0-9]+)')::int req from stats) select array[sequence,(select idx from queue where n=peak)||'|'||peak,req||'|'||(ceil(req/16.0)::int*16)||'|'||(ceil(req/16.0)::int*16-req)] into strict a from sizing;
  else
   with candidates as(select string_to_array(x,',') c from regexp_split_to_table(f->>'/evidence/projekty.csv',chr(10)) x where x not like 'projekt%'), contract as(select substring(f->>'/evidence/umowa.txt' from 'partner (OPS-[A-F0-9]+)') receiver), matched as(select c[1] code,receiver,array_remove(array_remove(string_to_array(c[3],'+'),'STAN'),'SPRAWA') extra from candidates,contract where c[2]=receiver) select array[g.code,e.code||'|'||e.extra[1],g.code||'|'||g.receiver||'|RELEASE'] into strict a from matched g,matched e where cardinality(g.extra)=0 and cardinality(e.extra)=1;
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
 if has_schema_privilege('authenticated','agc_ctf_private','usage') or has_function_privilege('authenticated','agc_ctf_private.shadow_case(integer,text)','execute') then raise exception 'private access';end if;
end $test$;
rollback;
