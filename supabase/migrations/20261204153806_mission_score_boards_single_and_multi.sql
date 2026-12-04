-- Per-mission Single leaderboard visibility is opt-in. Ranked values are net.
create table agc_ctf_private.single_mission_visibility (
 member uuid primary key references auth.users(id) on delete cascade
);
alter table agc_ctf_private.single_mission_visibility enable row level security;
revoke all on agc_ctf_private.single_mission_visibility from public,anon,authenticated;

create function public.genesis_single_mission_board(p_visible boolean default null)
 returns jsonb language plpgsql security definer set search_path='' as $f$
declare u uuid:=auth.uid();
begin
 perform agc_ctf_private.require_mode('single');
 if u is null then raise exception 'Zaloguj się';end if;
 if p_visible is true then insert into agc_ctf_private.single_mission_visibility values(u) on conflict do nothing;
 elsif p_visible is false then delete from agc_ctf_private.single_mission_visibility where member=u;end if;
 return (
 with visible as (select member from agc_ctf_private.single_mission_visibility),
 contributions as (
  select p.member,p.mission,1000::bigint points from agc_ctf_private.bin_progress p join visible v using(member) where p.completed
  union all
  select a.member,a.mission,sum(a.points) from agc_ctf_private.single_attempts a join visible v using(member) where not a.accepted group by a.member,a.mission
  union all
  select a.member,a.mission,sum(a.points) from agc_ctf_private.solo_integrity a join visible v using(member) where a.mode='bin' group by a.member,a.mission
 ), scores as (
  select member,mission,sum(points) points from contributions group by member,mission
 ), ranked as (
  select s.*,row_number() over(partition by mission order by points desc,member) place
  from scores s where member<>u
 ), per_mission as (
  select r.mission,jsonb_agg(jsonb_build_object('nick',
   coalesce(case when p.show_nick_publicly then nullif(p.handle,'') end,'Gracz '||left(md5(r.member::text),8)),
   'points',r.points) order by r.place) entries
  from ranked r left join public.agc_profiles p on p.id=r.member
  where r.place<=3 group by r.mission
 )
 select jsonb_build_object('visible',exists(select from visible where member=u),
  'missions',coalesce((select jsonb_object_agg(mission,entries) from per_mission),'{}'::jsonb))
 );
end $f$;
revoke all on function public.genesis_single_mission_board(boolean) from public,anon;
grant execute on function public.genesis_single_mission_board(boolean) to authenticated;

-- Multi contributions are scoped to the current team in the authenticated event snapshot.
create function arena2035.mission_scores(p_event uuid,p_team uuid,p_mission int)
 returns jsonb language sql stable set search_path='' as $f$
 with actors as (
  select l.actor,sum(l.points) points
  from arena2035.log l
  where l.event=p_event and l.team=p_team and l.mission=p_mission and l.kind in ('score','wrong','copy','hint','adjust')
  group by l.actor
 ), named as (
  select coalesce((select nick from arena2035.member m where m.event=p_event and m.member=a.actor and m.team=p_team),
    case when a.actor is null then 'Korekta drużynowa' else 'Były operator' end) nick,a.points
  from actors a
 )
 select jsonb_build_object('points',coalesce(sum(points),0),'operators',
  coalesce(jsonb_agg(jsonb_build_object('nick',nick,'points',points) order by points desc,nick),'[]'::jsonb))
 from named;
$f$;
revoke all on function arena2035.mission_scores(uuid,uuid,int) from public,anon,authenticated;

do $migration$
declare d text:=pg_get_functiondef('public.agc_arena_match(text,jsonb)'::regprocedure);
begin
 if strpos(d,$old$'mission',m_id,'attemptsRemaining'$old$)=0 then raise exception 'Unexpected Multi snapshot';end if;
 d:=replace(d,$old$'mission',m_id,'attemptsRemaining'$old$,
  $new$'mission',m_id,'score',case when person.team is not null then arena2035.mission_scores(ev.id,person.team,m_id) end,'attemptsRemaining'$new$);
 execute d;
end $migration$;
