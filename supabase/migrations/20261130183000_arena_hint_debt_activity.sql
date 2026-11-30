do $migration$
declare src text:=pg_get_functiondef('public.agc_arena_match(text,jsonb)'::regprocedure);
begin
src:=replace(src,'''teamScores'',arena2035.team_scores', $x$'latestActivity',(select jsonb_build_object('id',l.id,'kind',l.kind,'mission',l.mission,'stage',l.stage,'points',l.points,'detail',l.detail,'nick',x.nick) from arena2035.log l left join arena2035.member x on x.event=l.event and x.member=l.actor where l.team=person.team and l.kind in('score','adjust','wrong','hint') order by l.id desc limit 1),'teamScores',arena2035.team_scores$x$);
src:=replace(src,'if action=''hint'' then
 if coalesce', 'if action=''hint'' then
 if coalesce');
src:=replace(src,$old$insert into arena2035.log(event,team,actor,mission,stage,kind,points,request_id) values(ev.id,person.team,u,m,st,'hint',-coalesce((ev.config->>'hintPenalty')::int,0),req) on conflict do nothing;$old$,$new$
 due:=coalesce((ev.config->>'hintPenalty')::int,0);
 if ev.config->>'scoreVersion'='2' then
 select coalesce(sum(penalty_due),0),greatest(0,coalesce(sum(points) filter(where kind in('score','wrong','hint','adjust')),0)) into booked,available_pts from arena2035.log where team=person.team and mission=m;
 booked:=least(due,greatest(0,base_points-booked));pts:=least(booked,available_pts);
 else booked:=0;pts:=due;end if;
 insert into arena2035.log(event,team,actor,mission,stage,kind,points,request_id,penalty_due) values(ev.id,person.team,u,m,st,'hint',-pts,req,booked) on conflict do nothing;
$new$);
execute src;
end $migration$;