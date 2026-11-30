do $migration$
declare src text:=pg_get_functiondef('public.agc_arena_match(text,jsonb)'::regprocedure);
begin
 src:=replace(src,'if action in (''history'',''report'') then','if action in (''history'',''report'') then
 host:=host and arena2035.can_export();');
 src:=replace(src,'if action=''stats'' then','if action=''stats'' then
 host:=host and arena2035.can_export();');
 src:=replace(src,'host or x.team=person.team or ev.config->>''ranking''=''true''','host or x.team=person.team');
 src:=replace(src,'''players'',(select','''ledgerRows'',(select coalesce(jsonb_agg(r||jsonb_build_object(''team'',t.id)),''[]'') from arena2035.team t cross join lateral jsonb_array_elements(arena2035.team_scores(ev.id,t.id)) r where t.event=ev.id and (host or t.id=person.team)),''players'',(select');
 execute src;
end $migration$;