begin;
do $test$ declare u uuid:=gen_random_uuid();v uuid:=gen_random_uuid();w uuid:=gen_random_uuid(); eid uuid; team1 uuid; team2 uuid; invite uuid; pub uuid; ans jsonb; code text; ret jsonb; base jsonb; m int; a int; denied boolean; begin
 insert into auth.users(id,is_anonymous,email_confirmed_at) values(u,false,now()),(v,false,now()),(w,false,now());
 perform set_config('request.jwt.claim.sub',u::text,true);insert into arena2035.organizer values(u);
 base:=jsonb_build_object('title','Test SQL','mode','TOURNAMENT','teams',2,'seats',2,'minutes',5,'missions',array[23,24,25,26,27,28],'passport',true,'hints',true,'publicBoard',true,'ranking',true,'hintPenalty',2,'wrongPenalty',3);
 eid:=(public.agc_arena_match('create',jsonb_build_object('config',base))->>'id')::uuid;
 select join_code,spectator into invite,pub from arena2035.event where id=eid;
 perform set_config('request.jwt.claim.sub',v::text,true);
 perform public.agc_arena_match('join',jsonb_build_object('code',invite,'nick','Tester'));select team into team1 from arena2035.member where member=v;
 perform set_config('request.jwt.claim.sub',w::text,true);perform public.agc_arena_match('join',jsonb_build_object('code',invite,'team',team1,'nick','Tester2'));
 perform set_config('request.jwt.claim.sub',u::text,true);perform public.agc_arena_match('start',jsonb_build_object('id',eid));
 perform set_config('request.jwt.claim.sub',(select member::text from arena2035.member where team=team1 order by joined,member limit 1),true);perform public.agc_arena_match('launch',jsonb_build_object('id',eid,'mission',23));perform public.agc_arena_match('open',jsonb_build_object('id',eid,'mission',23));
 for a in 1..12 loop
 perform set_config('request.jwt.claim.sub',(case when a%2=0 then w else v end)::text,true);
 base:=jsonb_build_object('id',eid,'mission',23,'stage',1,'answer','incorrect','request',gen_random_uuid());
 ret:=public.agc_arena_match('answer',base);
 if (ret->>'attempt')::int is distinct from a or (ret->>'delta')::int is distinct from 0 then raise exception 'attempt/debt % %',a,ret;end if;
 if public.agc_arena_match('answer',base)->>'replayed' is distinct from 'true' then raise exception 'request repeated';end if;
 if a in(3,5) or a>=10 then
 denied:=false;begin perform public.agc_arena_match('answer',base||jsonb_build_object('request',gen_random_uuid()));exception when others then denied:=sqlerrm like 'Blokada drużyny%';end;
 if not denied then raise exception 'missing lock %',a;end if;
 update arena2035.log set created=created-interval '6 minutes' where event=eid and kind='wrong';
 end if;
 end loop;
 select arena2035.case_data(23,secret)->'answers' into ans from arena2035.instance where team=team1 and mission=23;
 for a in 1..3 loop ret:=public.agc_arena_match('answer',jsonb_build_object('id',eid,'mission',23,'stage',a,'answer',ans->>(a-1),'request',gen_random_uuid()));end loop;
 code:=ret->>'flag';
 for a in 1..3 loop ret:=public.agc_arena_match('flag',jsonb_build_object('id',eid,'mission',23,'answer','incorrect','request',gen_random_uuid()));
 if (ret->>'attempt')::int is distinct from a then raise exception 'flag attempt %',a;end if;end loop;
 update arena2035.log set created=created-interval '6 minutes' where event=eid and kind='wrong';
 ret:=public.agc_arena_match('flag',jsonb_build_object('id',eid,'mission',23,'answer',code,'request',gen_random_uuid()));
 if ret->>'accepted' is distinct from 'true' then raise exception 'flag failed';end if;
 if (select sum(points) from arena2035.log where team=team1 and kind in('adjust','score','hint','wrong'))<>(select sum((j->>'net')::int) from jsonb_array_elements(arena2035.team_scores(eid,team1))j) then raise exception 'ledger mismatch';end if;
end $test$;
rollback;