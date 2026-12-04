begin;
do $quality$
declare pack jsonb; fixture text; lost text; cap int; phase int; best text; best_cost int; stages text[];
begin
 for i in 1..36 loop
  pack:=agc_ctf_private.crypto_evidence_full('verify:'||i);
  fixture:=pack#>>'{files,02-stol-audytowy.csv}';
  lost:=substring(pack#>>'{files,03-odbiorca.txt}' from 'Karta (D[0-9]+)');
  cap:=substring(pack#>>'{files,03-odbiorca.txt}' from 'limitu? (?:ujawnienia )?([0-9]+)')::int;
  if lost is null or cap is null then raise exception 'missing audit rule';end if;
  for phase in 1..2 loop
   with parsed as (
    select split_part(l,';',1) id,split_part(l,';',2) issuer,string_to_array(split_part(l,';',3),'+') tags,
     split_part(l,';',4)::int cost,split_part(l,';',5) access,split_part(l,';',6) seal,split_part(l,';',7)::int age
    from unnest(string_to_array(fixture,chr(10))) with ordinality t(l,n) where n>1
   ), eligible as (
    select * from parsed where seal='OK' and age<=24 and (access='PUBLICZNY' or phase=2 and access='UMOWA') and (phase=1 or id<>lost)
   ), combos as (
    select array[a.id] docs from eligible a union all
    select array[a.id,b.id] from eligible a cross join eligible b where a.id<b.id union all
    select array[a.id,b.id,c.id] from eligible a cross join eligible b cross join eligible c where a.id<b.id and b.id<c.id
   )
   select array_to_string(combo.docs,'+'),sum(e.cost)::int into best,best_cost from combos combo
   join eligible e on e.id=any(combo.docs)
   where not exists(select from unnest(array['P','S','U','C','R']) wanted(claim) where not exists(select from eligible q where q.id=any(combo.docs) and wanted.claim=any(q.tags)))
    and exists(select from eligible a cross join eligible b where a.id=any(combo.docs) and b.id=any(combo.docs) and a.issuer<>b.issuer and 'P'=any(a.tags) and 'U'=any(b.tags))
   group by combo.docs order by sum(e.cost),cardinality(combo.docs),array_to_string(combo.docs,'+') collate "C" limit 1;
   if best is distinct from pack->'answers'->>(phase-1) then raise exception 'independent optimization disagrees';end if;
  end loop;
  if (case when best_cost<=cap then 'PRZEKAZ|'||best_cost else 'WSTRZYMAJ|'||(best_cost-cap) end) is distinct from pack->'answers'->>2 then raise exception 'audit cap mismatched';end if;
 end loop;
end $quality$;
do $test$ declare u uuid:=gen_random_uuid();v uuid:=gen_random_uuid();w uuid:=gen_random_uuid(); eid uuid; team1 uuid; team2 uuid; invite uuid; pub uuid; ans jsonb; code text; ret jsonb; base jsonb; m int; a int; denied boolean; begin
 insert into auth.users(id,is_anonymous,email_confirmed_at) values(u,false,now()),(v,false,now()),(w,false,now());
 insert into agc_ctf_private.mode_pass(member_id,mode,expires_at) values(u,'single',now()+interval '1 month'),(v,'single',now()+interval '1 month'),(w,'single',now()+interval '1 month');
 perform set_config('request.jwt.claim.sub',u::text,true);insert into arena2035.organizer values(u);
 base:=jsonb_build_object('title','Test SQL','mode','TOURNAMENT','teams',2,'seats',2,'minutes',5,'missions',array[1006],'passport',true,'hints',true,'publicBoard',true,'ranking',true,'hintPenalty',2,'wrongPenalty',3);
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
 for m in 1006..1006 loop ret:=public.agc_arena_match('open',jsonb_build_object('id',eid,'mission',m));
 if ret->>'flag' is not null or ret ? 'answers' or ret->'solvedPacks' is distinct from '[]'::jsonb or not ((ret->'files') ? '02-stol-audytowy.csv') then raise exception 'early disclosure';end if;
 select agc_ctf_private.crypto_evidence_full(secret::text)->'answers' into ans from arena2035.instance where team=team1 and mission=m;
 if public.agc_arena_match('hint',jsonb_build_object('id',eid,'mission',m,'stage',1,'request',gen_random_uuid()))->>'hint' is null then raise exception 'empty hint';end if;

 ret:=public.agc_arena_match('answer',jsonb_build_object('id',eid,'mission',m,'stage',1,'answer','INVALID','request',gen_random_uuid()));
 if ret->>'accepted' is distinct from 'false' then raise exception 'wrong answer accepted';end if;
 for a in 1..2 loop
   ret:=public.agc_arena_match('answer',jsonb_build_object('id',eid,'mission',m,'stage',a,'answer',ans->>(a-1),'request',gen_random_uuid()));
   if ret->>'accepted' is distinct from 'true' then raise exception 'analysis rejected';end if;
 end loop;
 ret:=public.agc_arena_match('open',jsonb_build_object('id',eid,'mission',m));
 if ret->>'reviewWait' is distinct from 'true' or ret->>'flag' is not null then raise exception 'analyst view failed';end if;
 ret:=public.agc_arena_match('answer',jsonb_build_object('id',eid,'mission',m,'stage',3,'answer',ans->>2,'request',gen_random_uuid()));
 if ret->>'reviewWait' is distinct from 'true' or ret->>'accepted' is distinct from 'false' then raise exception 'analyst approved own work';end if;
 perform set_config('request.jwt.claim.sub',w::text,true);
 ret:=public.agc_arena_match('open',jsonb_build_object('id',eid,'mission',m));
 if ret->>'next' is distinct from '3' or ret->>'reviewWait' is distinct from 'false' or ret->'solvedPacks' is distinct from jsonb_build_array(ans->>0,ans->>1) then raise exception 'reviewer handoff failed';end if;
 ret:=public.agc_arena_match('answer',jsonb_build_object('id',eid,'mission',m,'stage',3,'answer',ans->>2,'request',gen_random_uuid()));
 if ret->>'accepted' is distinct from 'true' or ret->>'flag' is null then raise exception 'reviewer rejected';end if;
 code:=ret->>'flag';for a in 1..2 loop perform public.agc_arena_match('flag',jsonb_build_object('id',eid,'mission',m,'answer',code,'request',gen_random_uuid()));end loop; perform set_config('request.jwt.claim.sub',v::text,true);
 end loop;
 if (select count(*) from arena2035.log where event=eid and kind='score')<>3 then raise exception 'score duplication';end if;
 if (select count(*) from arena2035.log where event=eid and kind='wrong')<>1 then raise exception 'penalty changed';end if;

 for m in 9..9 loop
 ret:=public.genesis_crypto_stage(m); if ret ? 'answers' or ret->>'review' is not null or ret->'solvedPacks' is distinct from '[]'::jsonb or ret->>'edition' is distinct from '2' then raise exception 'early disclosure';end if;
 select agc_ctf_private.crypto_evidence_full(seed::text||v::text)->'answers' into ans from agc_ctf_private.integrity_variant_key;
 for a in 0..2 loop ret:=public.genesis_crypto_stage(m,a,ans->>a);if ret->>'accepted'<>'true' then raise exception 'solo rejected';end if;end loop;
 if ret->'solvedPacks' is distinct from jsonb_build_array(ans->>0,ans->>1) then raise exception 'verified pack snapshots missing';end if;
 if ret->>'completed'<>'true' then raise exception 'solo incomplete';end if;
 end loop;
end $test$;
rollback;
