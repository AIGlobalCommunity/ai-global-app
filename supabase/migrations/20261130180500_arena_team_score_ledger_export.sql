create function arena2035.can_export() returns boolean language sql stable set search_path='' as $$
 select exists(select from auth.users where id=auth.uid() and email_confirmed_at is not null and not is_anonymous and lower(email)='mpiw123@gmail.com')
$$;
revoke all on function arena2035.can_export() from public, anon, authenticated;

create function arena2035.team_scores(e uuid,t uuid) returns jsonb language sql stable set search_path='' as $$
 with entries as (
 select case when kind='adjust' then null else actor end actor, points
 from arena2035.log where event=e and team=t and kind in ('score','wrong','hint','adjust')
 ), people as (
 select member actor,nick from arena2035.member where event=e and team=t
 union all select distinct x.actor,case when x.actor is null then 'Korekty organizatora' else 'Były uczestnik' end from entries x
 where not exists(select from arena2035.member m where m.event=e and m.team=t and m.member=x.actor)
 )
 select coalesce(jsonb_agg(to_jsonb(row) order by net desc,nick),'[]') from (
 select p.actor,p.nick,coalesce(sum(greatest(x.points,0)),0) plus,coalesce(sum(least(x.points,0)),0) minus,coalesce(sum(x.points),0) net
 from people p left join entries x on x.actor is not distinct from p.actor group by p.actor,p.nick
 ) row
$$;
revoke all on function arena2035.team_scores(uuid,uuid) from public, anon, authenticated;
do $migration$
declare src text:=pg_get_functiondef('public.agc_arena_match(text,jsonb)'::regprocedure);
needle text:='''members'',(select coalesce(jsonb_agg(jsonb_build_object(''nick'',nick';
begin
 if strpos(src,needle)=0 then raise exception 'Unknown arena state';end if;
 src:=replace(src,needle,'''canExport'',host and arena2035.can_export(),''teamScores'',arena2035.team_scores(ev.id,person.team),'||needle);
 needle:='if action in (''history'',''report'') then';
 if strpos(src,needle)=0 then raise exception 'Unknown arena history';end if;
 src:=replace(src,needle,'if action=''export'' then
 if not (host and arena2035.can_export()) then raise exception ''Brak uprawnień do eksportu'' using errcode=''42501'';end if;
 action:=''report'';
 end if;
 '||needle);
 execute src;
end $migration$;