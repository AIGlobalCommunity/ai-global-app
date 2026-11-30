-- Independent Jeopardy workspaces; preserve existing running/finished tournaments.
alter table arena2035.member add column selected_mission integer;
do $migration$
declare src text;
begin
src:=pg_get_functiondef('public.agc_arena_match(text,jsonb)'::regprocedure);
if strpos(src,$old$cfg:=(data->'config')||jsonb_build_object('scoreVersion',2);$old$)=0 then raise exception 'Arena create version mismatch';end if;
src:=replace(src,$old$cfg:=(data->'config')||jsonb_build_object('scoreVersion',2);$old$,$new$cfg:=(data->'config')||jsonb_build_object('scoreVersion',2,'missionMode','independent');$new$);
if strpos(src,$old$'canExport',host$old$)=0 then raise exception 'Arena state version mismatch';end if;
src:=replace(src,$old
end $migration$;canExport',host$old$,$new
end $migration$;missionStatus',(select coalesce(jsonb_agg(jsonb_build_object('mission',m_id,'stages',(select count(*) from arena2035.log l where l.team=person.team and l.mission=m_id and l.kind='score'),'completed',exists(select 1 from arena2035.log l where l.team=person.team and l.mission=m_id and l.kind='score' and l.stage=3),'operators',(select coalesce(jsonb_agg(jsonb_build_object('id',x.member,'nick',x.nick,'online',x.seen>now_at-interval '75 seconds')),'[]'::jsonb) from arena2035.member x where x.event=ev.id and x.team=person.team and x.selected_mission=m_id))),'[]'::jsonb) from unnest(ev.missions) m_id where person.team is not null),'canExport',host$new$);
if strpos(src,$old$if ev.config->>'scoreVersion'='2' and m is distinct from (select active_mission from arena2035.team where id=person.team)$old$)=0 then raise exception 'Arena gate mismatch';end if;
src:=replace(src,$old$if ev.config->>'scoreVersion'='2' and m is distinct from (select active_mission from arena2035.team where id=person.team)$old$,$new$if ev.config->>'scoreVersion'='2' and coalesce(ev.config->>'missionMode','shared')<>'independent' and m is distinct from (select active_mission from arena2035.team where id=person.team)$new$);
if strpos(src,$old$if action='open' then return jsonb_build_object('files'$old$)=0 then raise exception 'Arena open mismatch';end if;
src:=replace(src,$old$if action='open' then return jsonb_build_object('files'$old$,$new$if action='open' and ev.config->>'missionMode'='independent' then
 update arena2035.member set selected_mission=m where event=ev.id and member=u and team=person.team;
 end if;
 if action='open' then return jsonb_build_object('files'$new$);
if strpos(src,$old$elsif action='launch' then$old$)=0 then raise exception 'Arena launch mismatch';end if;
src:=replace(src,$old$elsif action='launch' then$old$,$new$elsif action='mission_exit' then
 if person.team is null or ev.config->>'missionMode'<>'independent' then raise exception 'Brak stanowiska';end if;
 update arena2035.member set selected_mission=null where event=ev.id and member=u and team=person.team;
 elsif action='launch' then
 if ev.config->>'missionMode'='independent' then raise exception 'Wybierz misję w katalogu';end if;$new$);
execute src;
src:=pg_get_functiondef('public.agc_arena_guest(text,jsonb)'::regprocedure);
if strpos(src,$old
end $migration$;heartbeat','launch','open'$old$)=0 then raise exception 'Arena guest mismatch';end if;
execute replace(src,$old
end $migration$;heartbeat','launch','open'$old$,$new
end $migration$;heartbeat','launch','mission_exit','open'$new$);
end $migration$;
update arena2035.event set config=config||jsonb_build_object('missionMode','independent') where state='lobby' and config->>'scoreVersion'='2';
