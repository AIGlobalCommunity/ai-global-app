-- One Multi policy and one scored Single route. Historical points are preserved.
do $migration$
declare d text:=pg_get_functiondef('public.agc_arena_match(text,jsonb)'::regprocedure); before_d text;
begin
 before_d:=d;
 d:=replace(d,$old$'missionMode','independent','official',coalesce(data->'config'->>'official','false')='true' or coalesce(data->'config'->>'mode','')='EXAM ARENA'$old$,$new$'missionMode','independent','official',true$new$);
 d:=replace(d,$old$case when ev.config->>'official'='true' then arena2035.official_attempts(ev.id,person.team,m_id) end$old$,$new$arena2035.official_attempts(ev.id,person.team,m_id)$new$);
 d:=replace(d,$old$ if ev.config->>'official'='true' then
  official_remaining:=arena2035.official_attempts(ev.id,person.team,m);
  if official_remaining=0 then
   return jsonb_build_object('accepted',false,'burned',true,'attemptsRemaining',0,'next',next_stage);
  end if;
 end if;$old$,$new$ official_remaining:=arena2035.official_attempts(ev.id,person.team,m);
 if official_remaining=0 then
  return jsonb_build_object('accepted',false,'burned',true,'attemptsRemaining',0,'next',next_stage);
 end if;$new$);
 if before_d=d or strpos(d,$old$ev.config->>'official'$old$)>0 or strpos(d,$old$'official',true$old$)=0 then
  raise exception 'Unexpected Multi attempt contract';
 end if;
 execute d;
end $migration$;

create table agc_ctf_private.single_attempts (
 member uuid not null references auth.users(id) on delete cascade,
 mission integer not null check(mission>0),
 request uuid not null,
 stage integer not null check(stage between 0 and 2),
 accepted boolean not null,
 points integer generated always as (case when accepted then 0 else -10 end) stored,
 primary key(member,mission,request)
);
alter table agc_ctf_private.single_attempts enable row level security;
revoke all on agc_ctf_private.single_attempts from public,anon,authenticated;

alter function public.genesis_binary_stage(integer,integer,integer,boolean) set schema agc_ctf_private;
alter function public.genesis_crypto_stage(integer,integer,text,boolean) set schema agc_ctf_private;
revoke all on function agc_ctf_private.genesis_binary_stage(integer,integer,integer,boolean) from public,anon,authenticated;
revoke all on function agc_ctf_private.genesis_crypto_stage(integer,integer,text,boolean) from public,anon,authenticated;

create function public.genesis_single_mission(p_mission int, p_step int default null,p_answer text default null,
 p_choice int default null,p_repeat boolean default false,p_request uuid default null)
 returns jsonb language plpgsql security definer set search_path='' as $f$
declare
 u uuid:=auth.uid(); p agc_ctf_private.bin_progress; res jsonb;
 has_answer boolean:=p_step is not null or p_answer is not null or p_choice is not null;
 replayed boolean:=false; invalid boolean:=false; stale boolean:=false;
 penalty integer:=0; total_penalty bigint; wrong bigint;
begin
 perform agc_ctf_private.require_mode('single');
 if u is null or p_mission is null or p_mission<1
  or p_mission>jsonb_array_length(agc_ctf_private.genesis_single_cases()) then raise exception 'Brak misji';end if;
 insert into agc_ctf_private.bin_progress(member,mission) values(u,p_mission) on conflict do nothing;
 select * into strict p from agc_ctf_private.bin_progress where member=u and mission=p_mission for update;
 if has_answer then
  replayed:=p_request is not null and exists(select from agc_ctf_private.single_attempts
   where member=u and mission=p_mission and request=p_request);
  if not replayed then
   invalid:=p_step is null or
     (p_mission<=3 and (p_answer is not null or p_choice is null or p_choice<0 or p_choice>=
       (jsonb_array_length(agc_ctf_private.genesis_single_cases()->(p_mission-1)->'questions'->p.step)-1))) or
     (p_mission>3 and (p_choice is not null or nullif(btrim(p_answer),'') is null));
   stale:=p.step=3 or p_step is distinct from p.step;
  end if;
 end if;
 if has_answer and not replayed and not invalid and not stale then
  if p_mission<=3 then res:=agc_ctf_private.genesis_binary_stage(p_mission,p_step,p_choice,false);
  else res:=agc_ctf_private.genesis_crypto_stage(p_mission,p_step,p_answer,false);end if;
  insert into agc_ctf_private.single_attempts(member,mission,request,stage,accepted)
   values(u,p_mission,coalesce(p_request,gen_random_uuid()),p_step,(res->>'accepted')::boolean)
   returning points into penalty;
 else
  if p_mission<=3 then res:=agc_ctf_private.genesis_binary_stage(p_mission,null,null,not has_answer and coalesce(p_repeat,false));
  else res:=agc_ctf_private.genesis_crypto_stage(p_mission,null,null,not has_answer and coalesce(p_repeat,false));end if;
 end if;
 select coalesce(sum(points),0),count(*) filter(where not accepted) into total_penalty,wrong
 from agc_ctf_private.single_attempts where member=u and mission=p_mission;
 return res||jsonb_build_object('replayed',replayed,'invalid',invalid,'stale',stale,'penalty',-penalty,
  'wrong',wrong,'penaltyTotal',-total_penalty,'missionPoints',case when (res->>'completed')::boolean then 1000 else 0 end+total_penalty);
end $f$;
revoke all on function public.genesis_single_mission(integer,integer,text,integer,boolean,uuid) from public,anon;
grant execute on function public.genesis_single_mission(integer,integer,text,integer,boolean,uuid) to authenticated;

-- Keep older clients on the scored route while the updated site is deployed.
create function public.genesis_binary_stage(p_mission integer,p_step integer default null,p_choice integer default null,p_repeat boolean default false)
 returns jsonb language sql security definer set search_path='' as $f$
 select public.genesis_single_mission(p_mission,p_step,null,p_choice,p_repeat,null)
 where p_mission between 1 and 3;
$f$;
create function public.genesis_crypto_stage(p_mission integer,p_step integer default null,p_answer text default null,p_repeat boolean default false)
 returns jsonb language sql security definer set search_path='' as $f$
 select public.genesis_single_mission(p_mission,p_step,p_answer,null,p_repeat,null)
 where p_mission>=4;
$f$;
revoke all on function public.genesis_binary_stage(integer,integer,integer,boolean),public.genesis_crypto_stage(integer,integer,text,boolean) from public,anon;
grant execute on function public.genesis_binary_stage(integer,integer,integer,boolean),public.genesis_crypto_stage(integer,integer,text,boolean) to authenticated;

-- Preserve the separate historical exam data, but the retired route cannot accept attempts.
revoke all on function public.genesis_single_exam(integer,integer,text,uuid) from public,anon,authenticated;

do $migration$
declare d text:=pg_get_functiondef('agc_ctf_private.agc_ctf_arena_help(integer,text)'::regprocedure);
begin
 if strpos(d,'greatest(0,sum(points)) points')=0 or
    strpos(d,'from agc_ctf_private.solo_integrity group by member) all_scores')=0 or
    strpos(d,'from agc_ctf_private.solo_integrity where member=me),0));')=0 then
  raise exception 'Unexpected Single ranking contract';
 end if;
 d:=replace(d,'greatest(0,sum(points)) points','sum(points) points');
 d:=replace(d,'from agc_ctf_private.solo_integrity group by member) all_scores',
   'from agc_ctf_private.solo_integrity group by member union all select member,0,0,sum(points) from agc_ctf_private.single_attempts where not accepted group by member) all_scores');
 d:=replace(d,'from agc_ctf_private.solo_integrity where member=me),0));',
   'from agc_ctf_private.solo_integrity where member=me),0)+coalesce((select sum(points) from agc_ctf_private.single_attempts where member=me),0));');
 execute d;
end $migration$;
