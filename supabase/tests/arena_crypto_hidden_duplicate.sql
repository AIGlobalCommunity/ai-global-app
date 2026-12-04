begin;
do $quality$
declare p jsonb; digest text; matched text; left_text text; right_text text; roster text; report text; actual_w int; actual_a int; raw_a int; displayed int; decision text; results text[]:='{}';
begin
 for i in 1..96 loop
  p:=agc_ctf_private.crypto_manifest(8,'dedup-fixture:'||i);
  digest:=lower(substring(p#>>'{files,01-reguly.txt}' from 'oczekiwany skrót ([0-9A-F]+)'));
  left_text:=p#>>'{files,02-eksport-lewy.csv}';right_text:=p#>>'{files,03-eksport-prawy.csv}';roster:=p#>>'{files,04-rejestr-osob.csv}';report:=p#>>'{files,05-raport.txt}';
  with a as (
   select split_part(l,';',1) id,split_part(l,';',2)::int n,lower(split_part(l,';',3)) d,replace(lower(split_part(l,';',4)),':','') fp from unnest(string_to_array(left_text,chr(10))) with ordinality t(l,x) where x>1
  ), b as (
   select split_part(l,';',1) id,split_part(l,';',2)::int n,lower(split_part(l,';',3)) d,replace(lower(split_part(l,';',4)),':','') fp from unnest(string_to_array(right_text,chr(10))) with ordinality t(l,x) where x>1
  ) select string_agg(a.id||'='||b.id,',' order by a.id collate "C") into matched from a join b using(n,d,fp);
  if matched is null or cardinality(string_to_array(matched,','))<>2 or matched is distinct from p->'answers'->>0 then raise exception 'ambiguous event identity';end if;
  with exports as (
   select lower(split_part(l,';',3)) d, replace(lower(split_part(l,';',4)),':','') fp,split_part(l,';',5) sig
   from unnest(string_to_array(left_text,chr(10))||string_to_array(right_text,chr(10)))l where split_part(l,';',1) not in ('ID','')
  ), people as (
   select lower(split_part(l,';',1)) fp,split_part(l,';',2) person,split_part(l,';',3) role,split_part(l,';',4) auth
   from unnest(string_to_array(roster,chr(10)))l where split_part(l,';',1)<>'ODCISK'
  ) select count(distinct person) filter(where role='W'),count(distinct person) filter(where role='A'),count(*) filter(where role='A')
   into actual_w,actual_a,raw_a from exports join people using(fp) where sig='OK' and auth='TAK' and d=digest;
  displayed:=substring(report from 'pokazał ([0-9]+)')::int;
  if raw_a is distinct from displayed or ('W='||actual_w||'|A='||actual_a) is distinct from p->'answers'->>1 then raise exception 'invalid quorum tally';end if;
  decision:=(case when actual_w>=2 and actual_a>=2 then 'DOPUSC|' else 'WSTRZYMAJ|' end)||(raw_a-actual_a);
  if decision is distinct from p->'answers'->>2 then raise exception 'wrong publication decision';end if;
  if decision<>all(results) then results:=array_append(results,decision);end if;
 end loop;
 if cardinality(results)<>4 then raise exception 'weak variant coverage';end if;
end $quality$;
do $test$ declare u uuid:=gen_random_uuid();v uuid:=gen_random_uuid();w uuid:=gen_random_uuid(); eid uuid; team1 uuid; team2 uuid; invite uuid; pub uuid; ans jsonb; code text; ret jsonb; base jsonb; m int; a int; denied boolean; begin
 insert into auth.users(id,is_anonymous,email_confirmed_at) values(u,false,now()),(v,false,now()),(w,false,now());
 insert into agc_ctf_private.mode_pass(member_id,mode,expires_at) values(u,'single',now()+interval '1 month'),(v,'single',now()+interval '1 month'),(w,'single',now()+interval '1 month');
 perform set_config('request.jwt.claim.sub',u::text,true);insert into arena2035.organizer values(u);
 base:=jsonb_build_object('title','Test SQL','mode','TOURNAMENT','teams',2,'seats',2,'minutes',5,'missions',array[1008],'passport',true,'hints',true,'publicBoard',true,'ranking',true,'hintPenalty',2,'wrongPenalty',3);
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
 for m in 1008..1008 loop ret:=public.agc_arena_match('open',jsonb_build_object('id',eid,'mission',m));
 if ret->>'flag' is not null or ret ? 'answers' or (ret->'files') ? '04-rejestr-osob.csv' or (ret->'files') ? '05-raport.txt' then raise exception 'early disclosure';end if;
 select arena2035.case_data(m,secret)->'answers' into ans from arena2035.instance where team=team1 and mission=m;
 if public.agc_arena_match('hint',jsonb_build_object('id',eid,'mission',m,'stage',1,'request',gen_random_uuid()))->>'hint' is null then raise exception 'empty hint';end if;

 ret:=public.agc_arena_match('answer',jsonb_build_object('id',eid,'mission',m,'stage',1,'answer','INVALID','request',gen_random_uuid()));
 if ret->>'accepted' is distinct from 'false' then raise exception 'wrong answer accepted';end if;
 for a in 1..2 loop
   ret:=public.agc_arena_match('answer',jsonb_build_object('id',eid,'mission',m,'stage',a,'answer',ans->>(a-1),'request',gen_random_uuid()));
   if ret->>'accepted' is distinct from 'true' then raise exception 'analysis rejected';end if;
   ret:=public.agc_arena_match('open',jsonb_build_object('id',eid,'mission',m));
   if not ((ret->'files') ? '04-rejestr-osob.csv') or ((ret->'files') ? '05-raport.txt') is distinct from (a=2) then raise exception 'wrong stage evidence in Multi';end if;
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

 for m in 11..11 loop
 ret:=public.genesis_crypto_stage(m); if ret ? 'answers' or ret->>'review' is not null or (ret->'files') ? '04-rejestr-osob.csv' or (ret->'files') ? '05-raport.txt' then raise exception 'early disclosure';end if;
 select agc_ctf_private.crypto_manifest(m-3,seed::text||v::text)->'answers' into ans from agc_ctf_private.integrity_variant_key;
 for a in 0..2 loop ret:=public.genesis_crypto_stage(m,a,ans->>a);if ret->>'accepted'<>'true' then raise exception 'solo rejected';end if; if not ((ret->'files') ? '04-rejestr-osob.csv') or ((ret->'files') ? '05-raport.txt') is distinct from (a>=1) then raise exception 'wrong stage evidence in Single';end if;end loop;
 if ret->>'completed'<>'true' then raise exception 'solo incomplete';end if;
 end loop;
end $test$;
rollback;
