begin;
do $test$
declare u uuid:=gen_random_uuid(); m int; i int; j int; v jsonb; f jsonb; a text[]; cols text[]; line text; id text; h text; flag text; blocked boolean;
begin
 insert into auth.users(id,is_anonymous) values(u,false);
 perform set_config('request.jwt.claim.sub',u::text,true);
 perform set_config('request.jwt.claims',jsonb_build_object('sub',u,'role','authenticated')::text,true);
 insert into public.agc_coin_ledger(member_id,amount,reason,request_id) values(u,80,'rollback test',gen_random_uuid());
 insert into agc_ctf_private.mode_pass(member_id,mode,expires_at) values(u,'single',now()+interval '1 month');
 blocked:=false;begin perform public.agc_ctf('unlock',39);exception when others then if sqlerrm='Ukończ poprzednią misję' then blocked:=true;else raise;end if;end;
 if not blocked then raise exception 'prerequisite';end if;
 insert into agc_ctf_private.progress(member_id,mission,secret,solved) values(u,38,replace(gen_random_uuid()::text,'-',''),true);
 for m in 39..40 loop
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
  v:=(f->>'/evidence/field.json')::jsonb;
  if m=39 then
   with mods as(select r from jsonb_array_elements(v->'items') r)
   select array[(x.r->>0)||'|'||(y.r->>0)||'|'||(z.r->>0),(y.r->>2)||'|'||(z.r->>2)] into strict a from mods x join mods y on x.r->>3=y.r->>2 join mods z on y.r->>3=z.r->>2 where x.r->>2='START' and z.r->>3='LEAD' and (x.r->>4)::int+(y.r->>4)::int+(z.r->>4)::int<=4;
  else
   with links as(select r from jsonb_array_elements(v->'items') r where r->>2='rezerwowy')
   select array['EDGE|'||(x.r->>1)||'|VAULT',(y.r->>0)||'|VAULT|'||(v->>'target')] into strict a from links x join links y on x.r->>1=y.r->>0 where x.r->>0='EDGE' and y.r->>1='VAULT' and y.r->>3<>v->>'target';
  end if;
  if public.agc_ctf_operation_stage(m,'state',0,'')->>'supplement' is not null or f::text like '%Próba przełączenia po zmianie profilu%' then raise exception 'early evidence';end if;
  for i in 1..3 loop
   v:=public.agc_ctf_operation_stage(m,'answer',i-1,'incorrect'); if (v->>'accepted')::bool or v->>'flag' is not null then raise exception 'wrong answer'; end if;
   v:=public.agc_ctf_operation_stage(m,'answer',i-1,a[i]);if not coalesce((v->>'accepted')::bool,false) then raise exception 'OP% stage%',m,i;end if;
   if i=1 then
    line:=v->>'supplement';
    if line is null or line is distinct from public.agc_ctf_operation_stage(m,'state',1,'')->>'supplement' then raise exception 'unstable supplement';end if;
    if m=39 then a[3]:=case when line like '%traci%' then 'PRZEPLANUJ' else 'UTRZYMAJ' end;
    else a[3]:=case when line like '%zapisu: ACK.%' then 'PRZYWROC' else 'WSTRZYMAJ' end;
    end if;
   end if;
   if i<3 and v->>'flag' is not null then raise exception 'early disclosure';end if;
   if (public.agc_ctf_operation_stage(m,'answer',i-1,a[i])->>'accepted')::bool then raise exception 'replay';end if;
  end loop;
  flag:=v->>'flag';
  if flag is null or not (public.agc_ctf('submit',m,flag)->>'solved')::bool then raise exception 'flag';end if;
  v:=public.agc_ctf_foundation_report(m);
  if v<>jsonb_build_object('solved',true,'stage',3,'nice',4,'ecsf',1,'hints',4) then raise exception 'report %',v;end if;
  if position(a[3] in public.agc_ctf_help(m,'review')->>'text')=0 then raise exception 'review';end if;
 end loop;
 if public.agc_coin_balance()<>38 then raise exception 'balance';end if;
 if has_schema_privilege('authenticated','agc_ctf_private','usage') or has_function_privilege('authenticated','agc_ctf_private.shadow_field(integer,text)','execute') then raise exception 'private access';end if;
end $test$;
rollback;
