begin;
do $copy_test$
declare u uuid:=gen_random_uuid(); request_id uuid:=gen_random_uuid(); other_id uuid:=gen_random_uuid(); actual jsonb;
begin
 insert into auth.users(id,is_anonymous,email_confirmed_at) values(u,false,now());
 insert into agc_ctf_private.mode_pass(member_id,mode,expires_at) values(u,'single',now()+interval '1 month');
 perform set_config('request.jwt.claim.sub',u::text,true);
 perform public.genesis_single_mission(17);
 insert into agc_ctf_private.solo_integrity(member,mode,mission,request,points)
 values(u,'bin',2,gen_random_uuid(),-10);
 if public.genesis_solo_copy('bin',17,request_id)<>-25 then raise exception 'Missing Single copy deduction';end if;
 if public.genesis_solo_copy('bin',17,request_id)<>0 then raise exception 'Duplicate request charged';end if;
 if public.genesis_solo_copy('bin',17,other_id)<>0 then raise exception 'Short duplicate charged';end if;
 if (select points from agc_ctf_private.solo_integrity where member=u and request=request_id) is distinct from -25
 then raise exception 'Wrong ledger amount';end if;
 actual:=public.genesis_single_mission(17);
 if actual->>'missionPoints' is distinct from '-25' or actual->>'copyPenalty' is distinct from '25'
 then raise exception 'Mission score is stale';end if;
 if public.agc_ctf_arena_help(1,'status')->>'points' is distinct from '-35'
 or not (public.agc_ctf_arena_help(1,'ranking') @> '[{"points":-35,"mine":true}]')
 then raise exception 'Analytics and rank do not include copy plus history';end if;
 update agc_ctf_private.bin_progress set step=3,completed=true where member=u and mission=17;
 if public.genesis_solo_copy('bin',17,gen_random_uuid())<>0 then raise exception 'Review was charged';end if;
end $copy_test$;
rollback;
