-- Public time series retain the opening score even after the feed rolls over.
do $migration$
declare current_def text:=pg_get_functiondef('public.agc_arena_match(text,jsonb)'::regprocedure);
needle text:='''missions'',ev.missions,''board'',arena2035.board(ev.id),''history''';
replacement text:=$body$'missions',ev.missions,'start',ev.start_at,'paused',ev.paused_at,'board',arena2035.board(ev.id),'series',(select coalesce(jsonb_agg(to_jsonb(s) order by bucket),'[]') from (select team,date_bin(make_interval(mins=>greatest(1,ceil((ev.config->>'minutes')::numeric/60)::int)),created,ev.start_at) bucket,sum(points) delta from arena2035.log where event=ev.id and kind in('score','adjust','wrong','hint') group by team,bucket)s),'history'$body$;
begin
 if strpos(current_def,needle)=0 then raise exception 'Unexpected tournament RPC version'; end if;
 execute replace(current_def,needle,replacement);
end $migration$;