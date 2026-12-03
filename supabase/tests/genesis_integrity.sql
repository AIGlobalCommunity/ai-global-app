begin;
do $$ declare u uuid:=gen_random_uuid(); c jsonb; s jsonb; e uuid:=gen_random_uuid(); i int; j int; begin insert into auth.users(id,is_anonymous) values(u,false);perform set_config('request.jwt.claim.sub',u::text,true);insert into agc_ctf_private.mode_pass(member_id,mode,expires_at) values(u,'single',now()+interval '1 month'); c:=public.genesis_single_cases();if jsonb_array_length(c)<>3 or exists(select from jsonb_array_elements(c) t where t ?| array['answers','result','review','questions']) then raise exception 'key leakage';end if; for i in 1..3 loop s:=public.genesis_binary_stage(i); if (s->>'step')::int<>0 then raise exception 'start';end if; if public.genesis_solo_copy('bin',i,e)<>-10 or public.genesis_solo_copy('bin',i,e)<>0 then raise exception 'penalty';end if; e:=gen_random_uuid();for j in 0..2 loop for opt in 0..3 loop s:=public.genesis_binary_stage(i,j,opt);exit when (s->>'accepted')::bool;end loop; if (s->>'step')::int<>j+1 then raise exception 'validation';end if;end loop; if not s?'review' then raise exception 'review';end if; end loop; perform public.agc_ctf_arena_help(1,'ranking');begin perform public.genesis_integrity_events();raise exception 'access';exception when insufficient_privilege then null;end;end $$;
do $test$
declare h uuid:=gen_random_uuid();u uuid:=gen_random_uuid();e uuid;t uuid;data jsonb;r jsonb;req uuid:=gen_random_uuid();
begin
 insert into auth.users(id,is_anonymous) values(h,false),(u,false);
 insert into arena2035.organizer(member) values(h);
 perform set_config('request.jwt.claim.sub',h::text,true);
 e:=(public.agc_arena_match('create','{"config":{"mode":"TEAM CTF","title":"Rollback test","teams":2,"seats":2,"missions":[23],"minutes":5}}')->>'id')::uuid;
 select id into t from arena2035.team where event=e order by slot limit 1;
 insert into arena2035.member(event,member,team,nick) values(e,u,t,'Test');
 update arena2035.event set state='running',deadline=now()+interval '5 min' where id=e;
 perform set_config('request.jwt.claim.sub',u::text,true);
 data:=jsonb_build_object('id',e,'mission',23,'request',req);
 r:=public.agc_arena_match('open',data);if not (r->>'integrity')::boolean then raise exception 'missing protection';end if;
 insert into arena2035.log(event,team,actor,mission,stage,kind,points) values(e,t,u,23,1,'score',13);
 r:=public.agc_arena_match('copy',data);
 if (r->>'points')::int is distinct from -10 then raise exception 'penalty %',r;end if;
 perform public.agc_arena_match('copy',data);
 perform public.agc_arena_match('copy',data||jsonb_build_object('request',gen_random_uuid()));
 if (select count(*) from arena2035.log where event=e and kind='copy')<>1 then raise exception 'duplicate';end if;
 if not exists(select from jsonb_array_elements(arena2035.team_scores(e,t)) x where x->>'actor'=u::text and (x->>'net')::int=3) then raise exception 'team ledger';end if;
 if not exists(select from jsonb_array_elements(arena2035.board(e)) x where x->>'id'=t::text and (x->>'points')::int=3) then raise exception 'board';end if;
end $test$;

do $variants$
declare u uuid; reference jsonb; sample jsonb;
begin
 for i in 1..2 loop
  u:=gen_random_uuid();insert into auth.users(id,is_anonymous) values(u,false);
  perform set_config('request.jwt.claim.sub',u::text,true);
  insert into agc_ctf_private.mode_pass(member_id,mode,expires_at) values(u,'single',now()+interval '1 month');
  sample:=public.genesis_single_cases();
  if sample is distinct from public.genesis_single_cases() then raise exception 'Unstable catalog';end if;
  if reference=sample then raise exception 'Identical variants';end if;
  reference:=sample;
 end loop;
end $variants$;
rollback;
