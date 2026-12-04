begin;
do $test$ declare u uuid:=gen_random_uuid();v uuid:=gen_random_uuid();w uuid:=gen_random_uuid(); eid uuid; team1 uuid; team2 uuid; invite uuid; pub uuid; ans jsonb; code text; ret jsonb; base jsonb; m int; a int; denied boolean; begin
 insert into auth.users(id,is_anonymous,email_confirmed_at) values(u,false,now()),(v,false,now()),(w,false,now());
 insert into agc_ctf_private.mode_pass(member_id,mode,expires_at) values(u,'single',now()+interval '1 month'),(v,'single',now()+interval '1 month'),(w,'single',now()+interval '1 month');
 perform set_config('request.jwt.claim.sub',u::text,true);insert into arena2035.organizer values(u);
 base:=jsonb_build_object('title','Test SQL','mode','TOURNAMENT','teams',2,'seats',2,'minutes',5,'missions',array[1015,1016],'passport',true,'hints',true,'publicBoard',true,'ranking',true,'hintPenalty',2,'wrongPenalty',3);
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
 for m in 1015..1016 loop ret:=public.agc_arena_match('open',jsonb_build_object('id',eid,'mission',m));
 if ret->>'flag' is not null or ret ? 'answers' or (ret->'files') ? (array['03-cr015-kalibracja.csv','03-cr016-operacje.csv'])[case when m>1000 then m-1014 else m-17 end] or (ret->'files') ? (array['04-cr015-termin.txt','04-cr016-kontrola.csv'])[case when m>1000 then m-1014 else m-17 end] then raise exception 'early disclosure';end if;
 select arena2035.case_data(m,secret)->'answers' into ans from arena2035.instance where team=team1 and mission=m;
 if public.agc_arena_match('hint',jsonb_build_object('id',eid,'mission',m,'stage',1,'request',gen_random_uuid()))->>'hint' is null then raise exception 'empty hint';end if;

 ret:=public.agc_arena_match('answer',jsonb_build_object('id',eid,'mission',m,'stage',1,'answer','INVALID','request',gen_random_uuid()));
 if ret->>'accepted' is distinct from 'false' or (ret->>'attemptsRemaining')::int is distinct from 2 then raise exception 'wrong answer or remaining attempts';end if;
 for a in 1..2 loop
   ret:=public.agc_arena_match('answer',jsonb_build_object('id',eid,'mission',m,'stage',a,'answer',ans->>(a-1),'request',gen_random_uuid()));
   if ret->>'accepted' is distinct from 'true' then raise exception 'analysis rejected';end if;
   ret:=public.agc_arena_match('open',jsonb_build_object('id',eid,'mission',m));
   if not ((ret->'files') ? (array['03-cr015-kalibracja.csv','03-cr016-operacje.csv'])[case when m>1000 then m-1014 else m-17 end]) or ((ret->'files') ? (array['04-cr015-termin.txt','04-cr016-kontrola.csv'])[case when m>1000 then m-1014 else m-17 end]) is distinct from (a=2) then raise exception 'wrong stage evidence in Multi';end if;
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
 if (select count(*) from arena2035.log where event=eid and kind='score')<>6 then raise exception 'score duplication';end if;
 if (select count(*) from arena2035.log where event=eid and kind='wrong')<>2 then raise exception 'penalty changed';end if;

 for m in 18..19 loop
 ret:=public.genesis_single_mission(m); if ret ? 'answers' or ret->>'review' is not null or (ret->'files') ? (array['03-cr015-kalibracja.csv','03-cr016-operacje.csv'])[case when m>1000 then m-1014 else m-17 end] or (ret->'files') ? (array['04-cr015-termin.txt','04-cr016-kontrola.csv'])[case when m>1000 then m-1014 else m-17 end] then raise exception 'early disclosure';end if;
 ret:=public.genesis_single_mission(m,0,'INVALID');
 if (ret->>'scoreDelta')::int is distinct from -350 or ret->>'accepted' is distinct from 'false' then raise exception 'Single penalty';end if;
 select agc_ctf_private.crypto_manifest(m-3,seed::text||v::text)->'answers' into ans from agc_ctf_private.integrity_variant_key;
 for a in 0..2 loop ret:=public.genesis_single_mission(m,a,ans->>a);if ret->>'accepted'<>'true' then raise exception 'solo rejected';end if; if not ((ret->'files') ? (array['03-cr015-kalibracja.csv','03-cr016-operacje.csv'])[case when m>1000 then m-1014 else m-17 end]) or ((ret->'files') ? (array['04-cr015-termin.txt','04-cr016-kontrola.csv'])[case when m>1000 then m-1014 else m-17 end]) is distinct from (a>=1) then raise exception 'wrong stage evidence in Single';end if;end loop;
 if ret->>'completed'<>'true' or (ret->>'scoreDelta')::int is distinct from 1000 or (ret->>'missionPoints')::int is distinct from 650 then raise exception 'solo incomplete or wrong points';end if;
 end loop;
end $test$;
rollback;
