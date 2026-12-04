begin;
do $rules$
declare admin uuid:=gen_random_uuid(); a uuid:=gen_random_uuid(); b uuid:=gen_random_uuid(); outsider uuid:=gen_random_uuid(); eid uuid; team1 uuid; code uuid; req uuid; result jsonb; ans jsonb; flag text; points int;
begin
 insert into auth.users(id,is_anonymous,email_confirmed_at) values(admin,false,now()),(a,false,now()),(b,false,now()),(outsider,false,now());
 insert into agc_ctf_private.mode_pass(member_id,mode,expires_at) values(a,'single',now()+interval '1 month'),(b,'single',now()+interval '1 month'),(outsider,'single',now()+interval '1 month');
 perform set_config('request.jwt.claim.sub',admin::text,true);
 insert into arena2035.organizer values(admin);
 eid:=(public.agc_arena_match('create',jsonb_build_object('config',jsonb_build_object('title','Official fixture','mode','TEAM CTF','teams',2,'seats',2,'minutes',10,'missions',array[1012,1013,1014],'official',false)))->>'id')::uuid;
 if (select config->>'official' from arena2035.event where id=eid) is distinct from 'true' then raise exception 'host bypassed Multi policy';end if;
 -- Simulate a pre-migration event, which may have official=false.
 update arena2035.event set config=jsonb_set(config,'{official}','false') where id=eid;
 select join_code into strict code from arena2035.event where id=eid;
 perform set_config('request.jwt.claim.sub',a::text,true);
 perform public.agc_arena_match('join',jsonb_build_object('code',code,'nick','Analyst'));
 select team into strict team1 from arena2035.member where event=eid and member=a;
 perform set_config('request.jwt.claim.sub',b::text,true);
 perform public.agc_arena_match('join',jsonb_build_object('code',code,'team',team1,'nick','Reviewer'));
 perform set_config('request.jwt.claim.sub',outsider::text,true);
 perform public.agc_arena_match('join',jsonb_build_object('code',code,'nick','Another team'));
 if exists(select from arena2035.member where event=eid and member=outsider and team=team1) then
  raise exception 'test fixture did not put outsider on a separate team';end if;
 perform set_config('request.jwt.claim.sub',admin::text,true);
 perform public.agc_arena_match('start',jsonb_build_object('id',eid));
 perform set_config('request.jwt.claim.sub',a::text,true);
 result:=public.agc_arena_match('open',jsonb_build_object('id',eid,'mission',1012));
 if result->>'attemptsRemaining' is distinct from '3' then raise exception 'initial counter';end if;
 select arena2035.case_data(1012,secret)->'answers' into strict ans from arena2035.instance where team=team1 and mission=1012;
 result:=public.agc_arena_match('answer',jsonb_build_object('id',eid,'mission',1012,'stage',1,'answer','   ','request',gen_random_uuid()));
 if result->>'invalid' is distinct from 'true' or result->>'attemptsRemaining' is distinct from '3' then raise exception 'blank submission counted';end if;
 req:=gen_random_uuid();
 result:=public.agc_arena_match('answer',jsonb_build_object('id',eid,'mission',1012,'stage',1,'answer','WRONG1','request',req));
 if result->>'attemptsRemaining' is distinct from '2' or result->>'delta' is distinct from '0' then raise exception 'first official wrong';end if;
 result:=public.agc_arena_match('answer',jsonb_build_object('id',eid,'mission',1012,'stage',1,'answer','WRONG1','request',req));
 if result->>'replayed' is distinct from 'true' then raise exception 'official replay counted';end if;
 result:=public.agc_arena_match('answer',jsonb_build_object('id',eid,'mission',1012,'stage',1,'answer',ans->>0,'request',gen_random_uuid()));
 if result->>'accepted' is distinct from 'true' then raise exception 'valid stage after wrong';end if;
 perform set_config('request.jwt.claim.sub',b::text,true);
 result:=public.agc_arena_match('open',jsonb_build_object('id',eid,'mission',1012));
 if result->>'attemptsRemaining' is distinct from '2' then raise exception 'counter not shared';end if;
 result:=public.agc_arena_match('answer',jsonb_build_object('id',eid,'mission',1012,'stage',2,'answer','WRONG2','request',gen_random_uuid()));
 if result->>'attemptsRemaining' is distinct from '1' then raise exception 'second official wrong';end if;
 perform set_config('request.jwt.claim.sub',a::text,true);
 result:=public.agc_arena_match('answer',jsonb_build_object('id',eid,'mission',1012,'stage',2,'answer',ans->>1,'request',gen_random_uuid()));
 if result->>'accepted' is distinct from 'true' then raise exception 'valid stage before burn';end if;
 perform set_config('request.jwt.claim.sub',b::text,true);
 result:=public.agc_arena_match('answer',jsonb_build_object('id',eid,'mission',1012,'stage',3,'answer',ans->>2,'request',gen_random_uuid()));
 flag:=result->>'flag';if flag is null then raise exception 'final flag unavailable';end if;
 select sum(l.points) into points from arena2035.log l where event=eid and team=team1 and mission=1012 and kind='score';
 result:=public.agc_arena_match('flag',jsonb_build_object('id',eid,'mission',1012,'answer','WRONG_FLAG','request',gen_random_uuid()));
 if result->>'burned' is distinct from 'true' or result->>'attemptsRemaining' is distinct from '0' then raise exception 'wrong final flag did not burn';end if;
 result:=public.agc_arena_match('flag',jsonb_build_object('id',eid,'mission',1012,'answer',flag,'request',gen_random_uuid()));
 if result->>'burned' is distinct from 'true' then raise exception 'burned flag accepted';end if;
 if points<=0 or (select sum(l.points) from arena2035.log l where event=eid and team=team1 and mission=1012 and kind in('score','wrong')) is distinct from points or
  (select count(*) from arena2035.log l where event=eid and team=team1 and mission=1012 and kind='wrong')<>3 then raise exception 'points or ledger altered';end if;
 result:=public.agc_arena_match('state',jsonb_build_object('id',eid));
 if not ((result->'missionStatus') @> '[{"mission":1012,"attemptsRemaining":0},{"mission":1013,"attemptsRemaining":3}]') then raise exception 'stale catalog counter';end if;
 if not((result->'missionStatus') @> jsonb_build_array(jsonb_build_object('mission',1012,'score',jsonb_build_object('points',points,'operators',jsonb_build_array(jsonb_build_object('nick','Analyst'))))))
 then raise exception 'Team tile omitted credited operators or total';end if;
 perform set_config('request.jwt.claim.sub',outsider::text,true);
 result:=public.agc_arena_match('open',jsonb_build_object('id',eid,'mission',1012));
 if result->>'attemptsRemaining' is distinct from '3' then raise exception 'other team penalized';end if;
 result:=public.agc_arena_match('state',jsonb_build_object('id',eid));
 if not((result->'missionStatus') @> '[{"mission":1012,"score":{"points":0,"operators":[]}}]')
 or (result->'missionStatus')::text like '%Analyst%'
 then raise exception 'Another team can see private contributions';end if;


 perform set_config('request.jwt.claim.sub',a::text,true);
 result:=public.genesis_single_mission(17);
 if (result->>'missionPoints')::int<>0 or (result->'files') ? '03-odbior-ruch.csv' then raise exception 'initial Single state';end if;
 select agc_ctf_private.crypto_manifest(14,k.seed::text||a::text)->'answers' into strict ans from agc_ctf_private.integrity_variant_key k;
 req:=gen_random_uuid();
 result:=public.genesis_single_mission(17,0,'BAD',null,false,req);
 if result->>'penalty' is distinct from '350' or result->>'scoreDelta' is distinct from '-350' or result->>'missionPoints' is distinct from '-350' then raise exception 'first Single wrong';end if;
 result:=public.genesis_single_mission(17,0,'BAD',null,false,req);
 if result->>'replayed' is distinct from 'true' or result->>'missionPoints' is distinct from '-350' then raise exception 'Single repeat transport charged';end if;
 result:=public.genesis_single_mission(17,0,'   ',null,false,gen_random_uuid());
 if result->>'invalid' is distinct from 'true' or result->>'penalty' is distinct from '0' then raise exception 'empty Single input charged';end if;
 result:=public.genesis_single_mission(17,1,'STALE',null,false,gen_random_uuid());
 if result->>'stale' is distinct from 'true' or result->>'penalty' is distinct from '0' then raise exception 'stale Single input charged';end if;
 for j in 2..6 loop
  result:=public.genesis_single_mission(17,0,'BAD',null,false,gen_random_uuid());
  if result->>'wrong' is distinct from j::text or result->>'missionPoints' is distinct from ((-350)*j)::text then raise exception 'Single attempts blocked or not deducted';end if;
 end loop;
 if public.agc_ctf_arena_help(1,'status')->>'points' is distinct from '-2100' then raise exception 'Single total did not account for deductions';end if;
 if not (public.agc_ctf_arena_help(1,'ranking') @> '[{"points":-2100,"mine":true}]') then raise exception 'Single ranking did not account for deductions';end if;
 for j in 0..2 loop
  result:=public.genesis_single_mission(17,j,ans->>j,null,false,gen_random_uuid());
  if result->>'accepted' is distinct from 'true' or result->>'scoreDelta' is distinct from (case when j=2 then '1000' else '0' end) then raise exception 'correct Single submission after six wrong rejected or score not awarded';end if;
 end loop;
 if result->>'completed' is distinct from 'true' or result->>'missionPoints' is distinct from '-1100' or result->>'review' is null then raise exception 'Single completion scoring';end if;
 result:=public.genesis_single_mission(17,null,null,null,true,null);
 if result->>'missionPoints' is distinct from '-1100' or result->>'step' is distinct from '0' then raise exception 'Single replay reset ranking penalties';end if;
 result:=public.genesis_binary_stage(1,0,999);
 if result->>'invalid' is distinct from 'true' or result->>'penalty' is distinct from '0' then raise exception 'invalid selection charged';end if;
 select (((jsonb_array_length(agc_ctf_private.genesis_single_cases()->0->'questions'->0)-1)+(agc_ctf_private.genesis_single_cases()->0->'answers'->>0)::int-
    get_byte(sha256(convert_to(a::text||':1:0','UTF8')),0)%(jsonb_array_length(agc_ctf_private.genesis_single_cases()->0->'questions'->0)-1)+1)%(jsonb_array_length(agc_ctf_private.genesis_single_cases()->0->'questions'->0)-1)) into points;
 result:=public.genesis_binary_stage(1,0,points);
 if result->>'penalty' is distinct from '350' then raise exception 'Single multiple choice path not scored';end if;
 if has_function_privilege('authenticated','public.genesis_single_exam(integer,integer,text,uuid)','execute')
 or has_function_privilege('authenticated','agc_ctf_private.genesis_crypto_stage(integer,integer,text,boolean)','execute') then raise exception 'retired or unscored RPC is callable';end if;
 perform set_config('request.jwt.claim.sub',b::text,true);
 result:=public.genesis_single_mission(17);
 if result->>'wrong' is distinct from '0' or result->>'missionPoints' is distinct from '0' then raise exception 'Single penalty leaked between accounts';end if;
 -- Pre-change entries remain at the points originally posted.
 insert into agc_ctf_private.single_attempts(member,mission,request,stage,accepted,points)
 values(b,17,gen_random_uuid(),0,false,-10);
 result:=public.genesis_single_mission(17,0,'BAD',null,false,gen_random_uuid());
 if result->>'missionPoints' is distinct from '-360' or result->>'scoreDelta' is distinct from '-350'
 then raise exception 'Historical penalty was repriced';end if;

 perform set_config('request.jwt.claim.sub',outsider::text,true);
 result:=public.genesis_single_mission_board();
 if result->'missions' is distinct from '{}'::jsonb then raise exception 'Scores public by default';end if;
 perform set_config('request.jwt.claim.sub',a::text,true);
 perform public.genesis_single_mission_board(true);
 perform set_config('request.jwt.claim.sub',outsider::text,true);
 result:=public.genesis_single_mission_board();
 if not(result->'missions'->'17' @> '[{"points":-1100}]') or
   (result->'missions'->'17'->0 ? 'member') or result->>'visible' is distinct from 'false'
 then raise exception 'Single leaderboard did not respect opt-in or exposed an account ID';end if;
 perform set_config('request.jwt.claim.sub',a::text,true);
 perform public.genesis_single_mission_board(false);
 perform set_config('request.jwt.claim.sub',outsider::text,true);
 if public.genesis_single_mission_board()->'missions' is distinct from '{}'::jsonb
 then raise exception 'Scores remained public after opt-out';end if;
end $rules$;
rollback;
