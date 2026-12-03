begin;
do $test$
declare u uuid:=gen_random_uuid(); m int; i int; j int; v jsonb; f jsonb; a text[]; cols text[]; line text; id text; h text; flag text; blocked boolean;
begin
 insert into auth.users(id,is_anonymous) values(u,false);
 perform set_config('request.jwt.claim.sub',u::text,true);
 perform set_config('request.jwt.claims',jsonb_build_object('sub',u,'role','authenticated')::text,true);
 insert into public.agc_coin_ledger(member_id,amount,reason,request_id) values(u,80,'rollback test',gen_random_uuid());
 insert into agc_ctf_private.mode_pass(member_id,mode,expires_at) values(u,'single',now()+interval '1 month');
 blocked:=false;begin perform public.agc_ctf('unlock',33);exception when others then if sqlerrm='Ukończ poprzednią misję' then blocked:=true;else raise;end if;end;
 if not blocked then raise exception 'prerequisite';end if;
 insert into agc_ctf_private.progress(member_id,mission,secret,solved) values(u,32,replace(gen_random_uuid()::text,'-',''),true);
 for m in 33..34 loop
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
  if m=33 then
   select string_to_array(x,',') into strict cols from regexp_split_to_table(f->>'/evidence/pomiar.csv',chr(10)) x where x like 'GENESIS,%' and position(split_part(x,',',2) in (f->>'/evidence/ewidencja.csv'))=0;
   id:=cols[2];a:=array[id||'|'||cols[3]];
  else
   select split_part(x,',',1) into strict h from regexp_split_to_table(f->>'/evidence/zapisy.csv',chr(10)) x where x like '%,MIR-2,10:10,10:20';
   id:=substring(f->>'/evidence/alert.txt' from '(S-[0-9A-F]+)');a:=array[h||'|MIR-2'];
  end if;
  if public.agc_ctf_operation_stage(m,'state',0,'')->>'supplement' is not null or f::text like '%Próba przełączenia po zmianie profilu%' then raise exception 'early evidence';end if;
  for i in 1..3 loop
   v:=public.agc_ctf_operation_stage(m,'answer',i-1,'incorrect'); if (v->>'accepted')::bool or v->>'flag' is not null then raise exception 'wrong answer'; end if;
   v:=public.agc_ctf_operation_stage(m,'answer',i-1,a[i]);if not coalesce((v->>'accepted')::bool,false) then raise exception 'OP% stage%',m,i;end if;
   if i=1 then
    line:=v->>'supplement';
    if line is null or line is distinct from public.agc_ctf_operation_stage(m,'state',1,'')->>'supplement' then raise exception 'unstable supplement';end if;
    if m=33 then
     cols:=regexp_match(line,'asocjacji: ([0-9]+).*Odrzucone: ([0-9]+)');j:=cols[1]::int-cols[2]::int;
     a[2]:=cols[1]||'|'||j;a[3]:=id||'|'||case when j>0 then 'POTWIERDZONE' else 'BRAK' end;
    else
     select sum(split_part(x,',',3)::int) into j from regexp_split_to_table(f->>'/evidence/ramki.csv',chr(10)) x where split_part(x,',',2)=id and split_part(x,',',1)=h;
     a[2]:=id||'|'||j;j:=substring(line from 'na dysku ([0-9]+)')::int;
     a[3]:=id||'|'||j||'|'||case when j>0 then 'ZAPIS' else 'BRAK' end;
    end if;
   end if;
   if i<3 and v->>'flag' is not null then raise exception 'early disclosure';end if;
   if (public.agc_ctf_operation_stage(m,'answer',i-1,a[i])->>'accepted')::bool then raise exception 'replay';end if;
  end loop;
  flag:=v->>'flag';
  if flag is null or not (public.agc_ctf('submit',m,flag)->>'solved')::bool then raise exception 'flag';end if;
  v:=public.agc_ctf_foundation_report(m);
  if v<>jsonb_build_object('solved',true,'stage',3,'nice',case when m=33 then 3 else 4 end,'ecsf',1,'hints',4) then raise exception 'report %',v;end if;
  if position(a[3] in public.agc_ctf_help(m,'review')->>'text')=0 then raise exception 'review';end if;
 end loop;
 if public.agc_coin_balance()<>38 then raise exception 'balance';end if;
 if has_schema_privilege('authenticated','agc_ctf_private','usage') or has_function_privilege('authenticated','agc_ctf_private.network_observation(integer,text)','execute') then raise exception 'private access';end if;
end $test$;
rollback;
