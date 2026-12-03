-- Keep answer keys in the private schema. Existing public callers retain a redacted catalog.
alter function public.genesis_single_cases() set schema agc_ctf_private;
revoke all on function agc_ctf_private.genesis_single_cases() from public,anon,authenticated;
create table agc_ctf_private.bin_progress(
 member uuid references auth.users on delete cascade,mission integer check(mission between 1 and 3),
 step integer not null default 0 check(step between 0 and 3),completed boolean not null default false,
 started timestamptz not null default now(),changed timestamptz not null default now(),primary key(member,mission));
create table agc_ctf_private.solo_integrity(
 member uuid references auth.users on delete cascade, mode text check(mode in ('bin','single')),mission integer,
 request uuid,created timestamptz not null default clock_timestamp(),points integer not null default -10,
 primary key(member,request));
create index solo_integrity_window on agc_ctf_private.solo_integrity(member,mode,mission,created desc);
alter table agc_ctf_private.bin_progress enable row level security;
alter table agc_ctf_private.solo_integrity enable row level security;
revoke all on agc_ctf_private.bin_progress,agc_ctf_private.solo_integrity from public,authenticated,anon;
create function public.genesis_single_cases() returns jsonb language sql security definer set search_path='' as $$
 select jsonb_agg((c-'answers'-'questions'-'review'-'result') ||jsonb_build_object('step',coalesce(p.step,0),'completed',coalesce(p.completed,false)) order by n)
 from jsonb_array_elements(agc_ctf_private.genesis_single_cases()) with ordinality t(c,n)
 left join agc_ctf_private.bin_progress p on p.member=auth.uid() and p.mission=n $$;
create function public.genesis_binary_stage(p_mission int,p_step int default null,p_choice int default null,p_repeat boolean default false)
returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid(); p agc_ctf_private.bin_progress; c jsonb; q jsonb; result jsonb; cnt int; shift int; ok boolean:=false;
begin
 perform agc_ctf_private.require_mode('single');
 if u is null or p_mission is null or p_mission not between 1 and 3 then raise exception 'Brak misji';end if;
 c:=agc_ctf_private.genesis_single_cases()->(p_mission-1);
 insert into agc_ctf_private.bin_progress(member,mission) values(u,p_mission) on conflict do nothing;
 select * into strict p from agc_ctf_private.bin_progress where member=u and mission=p_mission for update;
 if p_repeat and p.step=3 then update agc_ctf_private.bin_progress set step=0 where member=u and mission=p_mission returning * into p;end if;
 if p.step<3 and p_choice is not null and p_step=p.step then
  cnt:=jsonb_array_length(c->'questions'->p.step)-1;
  shift:=get_byte(sha256(convert_to(u::text||':'||p_mission||':'||p.step,'UTF8')),0)%cnt;
  ok:=p_choice between 0 and cnt-1 and (p_choice+shift)%cnt=(c->'answers'->>p.step)::int;
  if ok then update agc_ctf_private.bin_progress set step=step+1,completed=completed or step=2,changed=clock_timestamp() where member=u and mission=p_mission returning * into p;end if;
 end if;
 result:=jsonb_build_object('step',p.step,'completed',p.completed,'accepted',ok,'operator',left(md5(u::text),8));
 if p.step=3 then return result||jsonb_build_object('review',c->'review','result',c->'result');end if;
 q:=c->'questions'->p.step;cnt:=jsonb_array_length(q)-1;
 shift:=get_byte(sha256(convert_to(u::text||':'||p_mission||':'||p.step,'UTF8')),0)%cnt;
 return result||jsonb_build_object('question',(select jsonb_build_array(q->0)||jsonb_agg(q->(1+(i+shift)%cnt) order by i) from generate_series(0,cnt-1)i));
end $$;
create function public.genesis_solo_copy(p_mode text,p_mission integer,p_event uuid) returns integer
language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid();
begin
 perform agc_ctf_private.require_mode('single');
 if u is null or p_event is null then raise exception 'Brak sesji';end if;
 perform pg_advisory_xact_lock(hashtextextended(u::text,0));
 if not ((p_mode='bin' and exists(select from agc_ctf_private.bin_progress where member=u and mission=p_mission and step<3))
 or (p_mode='single' and exists(select from agc_ctf_private.arena_progress where member_id=u and mission=p_mission and not solved))) then return 0;end if;
 if exists(select from agc_ctf_private.solo_integrity where member=u and mode=p_mode and mission=p_mission and created>clock_timestamp()-interval '10 seconds') then return 0;end if;
 insert into agc_ctf_private.solo_integrity(member,mode,mission,request) values(u,p_mode,p_mission,p_event) on conflict do nothing;
 return case when found then -10 else 0 end;
end $$;
revoke all on function public.genesis_single_cases(),public.genesis_binary_stage(int,int,int,boolean),public.genesis_solo_copy(text,int,uuid) from public,anon;
grant execute on function public.genesis_single_cases(),public.genesis_binary_stage(int,int,int,boolean),public.genesis_solo_copy(text,int,uuid) to authenticated;
do $rank$
declare d text:=pg_get_functiondef('agc_ctf_private.agc_ctf_arena_help(integer,text)'::regprocedure);
begin
 if strpos(d,'with scores as (')=0 then raise exception 'Unexpected single ranking';end if;
 d:=replace(d,'with scores as (','with previous as (');
 d:=replace(d,'), ranked as(', $scores$), scores as (
 select member_id,sum(started) started,sum(solved) solved,greatest(0,sum(points)) points from (
 select * from previous union all select member,count(*),count(*) filter(where completed),1000*count(*) filter(where completed) from agc_ctf_private.bin_progress group by member
 union all select member,0,0,sum(points) from agc_ctf_private.solo_integrity group by member) all_scores group by member_id
 ), ranked as($scores$);
 d:=replace(d,'where p.member_id=me and p.solved),0))','where p.member_id=me and p.solved),0)+1000*(select count(*) from agc_ctf_private.bin_progress where member=me and completed)+coalesce((select sum(points) from agc_ctf_private.solo_integrity where member=me),0))');
 execute d;
end $rank$;
create function public.genesis_integrity_events(p_before bigint default 0,p_limit int default 200) returns jsonb
language plpgsql stable security definer set search_path='' as $$
begin
 if not coalesce(arena2035.can_export(),false) then raise exception 'Tylko administrator' using errcode='42501';end if;
 return (select coalesce(jsonb_agg(to_jsonb(x) order by at desc),'[]') from (
 select * from (
 select created at,'Kampania' mode,left(md5(member_id::text),8) operator,null::text team,null::text tournament,mission,case when stage=-1 then 'copy' when accepted then 'credit' when stage=0 then 'bad_flag' else 'wrong' end kind,points from agc_ctf_private.campaign_score_ledger
 union all select created,mode,left(md5(member::text),8),null,null,mission,'copy',points from agc_ctf_private.solo_integrity
 union all select l.created,'Multi',left(md5(l.actor::text),8),t.name,e.title,l.mission,l.kind,l.points
 from arena2035.log l join arena2035.event e on e.id=l.event left join arena2035.team t on t.id=l.team where l.kind in ('copy','hint','wrong','credit','score') or (l.kind='adjust' and exists(select from arena2035.log c where c.id=l.settles and c.kind='copy'))
 ) all_events where p_before=0 or at<to_timestamp(p_before/1000.0) order by at desc limit least(greatest(coalesce(p_limit,200),1),1000)
 )x);
end $$;
revoke all on function public.genesis_integrity_events(bigint,int) from public,anon;
grant execute on function public.genesis_integrity_events(bigint,int) to authenticated;
create function public.genesis_integrity_operator() returns text language sql stable set search_path='' as $$
 select left(md5(auth.uid()::text),8) $$;
revoke all on function public.genesis_integrity_operator() from public,anon;
grant execute on function public.genesis_integrity_operator() to authenticated;
