begin;
do $tile_test$
declare u uuid:=gen_random_uuid(); another uuid:=gen_random_uuid(); cases jsonb; mission_score jsonb;
begin
 insert into auth.users(id,is_anonymous,email_confirmed_at) values(u,false,now()),(another,false,now());
 insert into agc_ctf_private.mode_pass(member_id,mode,expires_at) values(u,'single',now()+interval '1 month'),(another,'single',now()+interval '1 month');
 perform set_config('request.jwt.claim.sub',u::text,true);
 perform public.genesis_single_mission(17);
 perform public.genesis_solo_copy('bin',17,gen_random_uuid());
 perform public.genesis_single_mission(17,0,'INVALID_FIXTURE',null,false,gen_random_uuid());
 update agc_ctf_private.bin_progress set step=3,completed=true where member=u and mission=17;
 cases:=public.genesis_single_cases();
 mission_score:=public.genesis_single_mission(17);
 if cases->16->>'missionPoints' is distinct from '625' or cases->16->>'missionPoints' is distinct from mission_score->>'missionPoints'
 then raise exception 'Tile points not equal to confirmed net mission points';end if;
 if cases->16 ? 'answers' or cases->16 ? 'review' then raise exception 'Private case data leaked';end if;
 perform set_config('request.jwt.claim.sub',another::text,true);
 cases:=public.genesis_single_cases();
 if cases->16->>'missionPoints' is distinct from '0' then raise exception 'Another account score leaked to tiles';end if;
end $tile_test$;
rollback;
