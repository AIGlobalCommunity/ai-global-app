do $m$ declare src text:=pg_get_functiondef('public.agc_arena_match(text,jsonb)'::regprocedure);begin
if strpos(src,$a$select e.id,e.title,e.mode,case$a$)=0 then raise exception 'Unexpected arena version';end if;
src:=replace(src,$a$select e.id,e.title,e.mode,case$a$,$b$select e.id,e.title,e.mode,e.start_at,case$b$);
if strpos(src,$a$select title,join_code from arena2035.event where not closed$a$)=0 then raise exception 'Unexpected arena version';end if;
src:=replace(src,$a$select title,join_code from arena2035.event where not closed$a$,$b$select id,title,join_code,start_at from arena2035.event e where exists(select from arena2035.team t where t.event=e.id and (select count(*) from arena2035.member m where m.team=t.id)<e.seats) and not closed$b$);
if strpos(src,$a$if action='state' then
 return jsonb_build_object$a$)=0 then raise exception 'Unexpected arena version';end if;
src:=replace(src,$a$if action='state' then
 return jsonb_build_object$a$,$b$if action='state' then
 result:=jsonb_build_object$b$);
if strpos(src,$a$order by id)s));
end if;
if action='report' and$a$)=0 then raise exception 'Unexpected arena version';end if;
src:=replace(src,$a$order by id)s));
end if;
if action='report' and$a$,$b$order by id)s));
 if not host and ev.state='lobby' then result:=result||jsonb_build_object('config',ev.config-'missions','missions','[]'::jsonb,'catalog','[]'::jsonb,'unlocked','[]'::jsonb,'missionStatus','[]'::jsonb,'assignments','[]'::jsonb,'activeMission',null);end if;
 return result;
end if;
if action='report' and$b$);
if strpos(src,$a$'deadline',ev.deadline,'missions',ev.missions,'start'$a$)=0 then raise exception 'Unexpected arena version';end if;
src:=replace(src,$a$'deadline',ev.deadline,'missions',ev.missions,'start'$a$,$b$'deadline',ev.deadline,'missions',case when ev.state='lobby' then '{}'::int[] else ev.missions end,'start'$b$);
execute src;end $m$;