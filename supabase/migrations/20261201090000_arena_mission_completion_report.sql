do $m$ declare src text:=pg_get_functiondef('public.agc_arena_match(text,jsonb)'::regprocedure);begin
if strpos(src,$a$if action='stats' then
 host:=host and arena2035.can_export();$a$)=0 then raise exception 'Unexpected arena version';end if;
src:=replace(src,$a$if action='stats' then
 host:=host and arena2035.can_export();$a$,$b$if action='stats' then
 host:=host and arena2035.can_export();
 if not host then return jsonb_build_object('series',(select coalesce(jsonb_agg(to_jsonb(s) order by bucket),'[]') from(select team,date_bin(make_interval(mins=>greatest(1,ceil((ev.config->>'minutes')::numeric/60)::int)),created,ev.start_at) bucket,sum(points) delta from arena2035.log where event=ev.id and kind in('score','wrong','hint','adjust') and (host or team=person.team or ev.config->>'ranking'='true') group by team,bucket)s)); end if;$b$);
if strpos(src,$a$if action='export' then$a$)=0 then raise exception 'Unexpected arena version';end if;
src:=replace(src,$a$if action='export' then$a$,$b$if action='report' and not (host and arena2035.can_export()) then raise exception 'Raport dostępny tylko dla administratora' using errcode='42501';end if;
if action='export' then$b$);
if strpos(src,$a$'cells',(select$a$)=0 then raise exception 'Unexpected arena version';end if;
src:=replace(src,$a$'cells',(select$a$,$b$'completions',(select coalesce(jsonb_agg(jsonb_build_object('mission',l.mission,'team',l.team,'nick',coalesce(x.nick,'Były uczestnik'),'at',l.created) order by l.created),'[]') from arena2035.log l left join arena2035.member x on x.event=l.event and x.member=l.actor where l.event=ev.id and l.kind='score' and l.stage=3),'cells',(select$b$);
execute src;end $m$;