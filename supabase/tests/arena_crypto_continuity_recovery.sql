begin;
do $quality$
declare p jsonb; lines text[]; row_parts text[]; next_id text; last_id text; first_bad text; final_id text; checkpoint text; candidates int; decision text; results text[]:='{}';
begin
 for i in 1..96 loop
  p:=agc_ctf_private.crypto_manifest(7,'recovery-fixture:'||i);
  lines:=string_to_array(p#>>'{files,02-rejestr-ciaglosci.csv}',chr(10));next_id:='KOTWICA';last_id:=null;first_bad:=null;
  for j in 2..cardinality(lines) loop
   row_parts:=string_to_array(lines[j],';');final_id:=row_parts[1];
   if row_parts[2] is distinct from next_id then raise exception 'unreadable predecessor';end if;
   next_id:=row_parts[1];
   if first_bad is null then
    if row_parts[3]<>'PROD' or row_parts[4]<>'OK' or row_parts[5]<>'OK' then first_bad:=row_parts[1];else last_id:=row_parts[1];end if;
   end if;
  end loop;
  if first_bad is null or last_id is null or last_id||'|'||first_bad is distinct from p->'answers'->>0 then raise exception 'invalid recovery boundary';end if;
  select count(*),min(split_part(line,';',1)) into candidates,checkpoint
   from unnest(string_to_array(p#>>'{files,03-punkty-odzysku.csv}',chr(10)))line
   where split_part(line,';',2)=last_id and split_part(line,';',3)=first_bad and split_part(line,';',4)=final_id and
     split_part(line,';',5)='PROD' and split_part(line,';',6)='OK' and split_part(line,';',7)='AUDYT+ARCHIWUM';
  if candidates<>1 or 'IZOLUJ>'||checkpoint||'>ODTWORZ>ZWERYFIKUJ' is distinct from p->'answers'->>1 then raise exception 'ambiguous recovery plan';end if;
  decision:=case when (p#>>'{files,04-proba-odbiorowa.txt}') like '%zgodność treści BLAD%' then 'WSTRZYMAJ|ODTWORZENIE' when (p#>>'{files,04-proba-odbiorowa.txt}') like '%audyt potwierdzenia: BLAD%' then 'WSTRZYMAJ|AUDYT' else 'WZNOW|'||final_id end;
  if decision is distinct from p->'answers'->>2 then raise exception 'wrong restart decision';end if;
  decision:=split_part(decision,'|',1)||case when decision like 'WSTRZYMAJ%' then split_part(decision,'|',2) else '' end;
  if decision<>all(results) then results:=array_append(results,decision);end if;
 end loop;
 if cardinality(results)<>3 then raise exception 'weak variant coverage';end if;
end $quality$;
do $test$ declare u uuid:=gen_random_uuid();v uuid:=gen_random_uuid();w uuid:=gen_random_uuid(); eid uuid; team1 uuid; team2 uuid; invite uuid; pub uuid; ans jsonb; code text; ret jsonb; base jsonb; m int; a int; denied boolean; begin
 insert into auth.users(id,is_anonymous,email_confirmed_at) values(u,false,now()),(v,false,now()),(w,false,now());
 insert into agc_ctf_private.mode_pass(member_id,mode,expires_at) values(u,'single',now()+interval '1 month'),(v,'single',now()+interval '1 month'),(w,'single',now()+interval '1 month');
 perform set_config('request.jwt.claim.sub',u::text,true);insert into arena2035.organizer values(u);
 base:=jsonb_build_object('title','Test SQL','mode','TOURNAMENT','teams',2,'seats',2,'minutes',5,'missions',array[1007],'passport',true,'hints',true,'publicBoard',true,'ranking',true,'hintPenalty',2,'wrongPenalty',3);
 eid:=(public.agc_arena_match('create',jsonb_build_object('config',base))->>'id')::uuid;
 select join_code,spectator into invite,pub from arena2035.event where id=eid;
 if (select config->>'missionMode' from arena2035.event where id=eid) is distinct from 'independent' then raise exception 'Jeopardy default';end if;
 perform set_config('request.jwt.claim.sub',v::text,true);
 perform public.agc_arena_match('join',jsonb_build_object('code',invite,'nick','Tester'));select team into team1 from arena2035.member where member=v;
 perform public.agc_arena_match('chat',jsonb_build_object('id',eid,'text','tajna rozmowa'));
 perform set_config('request.jwt.claim.sub',w::text,true);
 denied:=false;begin perform public.agc_arena_match('start',jsonb_build_object('id',eid));exception when others then denied:=true;end;if not denied then raise exception 'host access';end if;
 perform public.agc_arena_match('join',jsonb_build_object('code',invite,'team',team1,'nick','Reviewer'));
 if not exists(select from arena2035.member where event=eid and team=team1 and member=w) then raise exception 'reviewer not assigned';end if;
 perform set_config('request.jwt.claim.sub',u::text,true);perform public.agc_arena_match('start',jsonb_build_object('id',eid));
 perform public.agc_arena_match('pause',jsonb_build_object('id',eid));perform public.agc_arena_match('resume',jsonb_build_object('id',eid));
 perform set_config('request.jwt.claim.sub',v::text,true);
 for m in 1007..1007 loop ret:=public.agc_arena_match('open',jsonb_build_object('id',eid,'mission',m));
 if ret->>'flag' is not null or ret ? 'answers' or (ret->'files') ? '03-punkty-odzysku.csv' or (ret->'files') ? '04-proba-odbiorowa.txt' then raise exception 'early disclosure';end if;
 select arena2035.case_data(m,secret)->'answers' into ans from arena2035.instance where team=team1 and mission=m;
 if public.agc_arena_match('hint',jsonb_build_object('id',eid,'mission',m,'stage',1,'request',gen_random_uuid()))->>'hint' is null then raise exception 'empty hint';end if;

 ret:=public.agc_arena_match('answer',jsonb_build_object('id',eid,'mission',m,'stage',1,'answer','INVALID','request',gen_random_uuid()));
 if ret->>'accepted' is distinct from 'false' then raise exception 'wrong answer accepted';end if;
 for a in 1..2 loop
   ret:=public.agc_arena_match('answer',jsonb_build_object('id',eid,'mission',m,'stage',a,'answer',ans->>(a-1),'request',gen_random_uuid()));
   if ret->>'accepted' is distinct from 'true' then raise exception 'analysis rejected';end if;
   ret:=public.agc_arena_match('open',jsonb_build_object('id',eid,'mission',m));
   if not ((ret->'files') ? '03-punkty-odzysku.csv') or ((ret->'files') ? '04-proba-odbiorowa.txt') is distinct from (a=2) then raise exception 'wrong stage evidence in Multi';end if;
 end loop;
 ret:=public.agc_arena_match('open',jsonb_build_object('id',eid,'mission',m));
 if ret->>'reviewWait' is distinct from 'true' or ret->>'flag' is not null then raise exception 'analyst view failed';end if;
 ret:=public.agc_arena_match('answer',jsonb_build_object('id',eid,'mission',m,'stage',3,'answer',ans->>2,'request',gen_random_uuid()));
 if ret->>'reviewWait' is distinct from 'true' or ret->>'accepted' is distinct from 'false' then raise exception 'analyst approved own work';end if;
 perform set_config('request.jwt.claim.sub',w::text,true);
 ret:=public.agc_arena_match('open',jsonb_build_object('id',eid,'mission',m));
 if ret->>'next' is distinct from '3' or ret->>'reviewWait' is distinct from 'false' then raise exception 'reviewer handoff failed';end if;
 ret:=public.agc_arena_match('answer',jsonb_build_object('id',eid,'mission',m,'stage',3,'answer',ans->>2,'request',gen_random_uuid()));
 if ret->>'accepted' is distinct from 'true' or ret->>'flag' is null then raise exception 'reviewer rejected';end if;
 code:=ret->>'flag';for a in 1..2 loop perform public.agc_arena_match('flag',jsonb_build_object('id',eid,'mission',m,'answer',code,'request',gen_random_uuid()));end loop; perform set_config('request.jwt.claim.sub',v::text,true);
 end loop;
 if (select count(*) from arena2035.log where event=eid and kind='score')<>3 then raise exception 'score duplication';end if;
 if (select count(*) from arena2035.log where event=eid and kind='wrong')<>1 then raise exception 'penalty changed';end if;

 for m in 10..10 loop
 ret:=public.genesis_crypto_stage(m); if ret ? 'answers' or ret->>'review' is not null or (ret->'files') ? '03-punkty-odzysku.csv' or (ret->'files') ? '04-proba-odbiorowa.txt' then raise exception 'early disclosure';end if;
 select agc_ctf_private.crypto_manifest(m-3,seed::text||v::text)->'answers' into ans from agc_ctf_private.integrity_variant_key;
 for a in 0..2 loop ret:=public.genesis_crypto_stage(m,a,ans->>a);if ret->>'accepted'<>'true' then raise exception 'solo rejected';end if; if not ((ret->'files') ? '03-punkty-odzysku.csv') or ((ret->'files') ? '04-proba-odbiorowa.txt') is distinct from (a>=1) then raise exception 'wrong stage evidence in Single';end if;end loop;
 if ret->>'completed'<>'true' then raise exception 'solo incomplete';end if;
 end loop;
end $test$;
rollback;
