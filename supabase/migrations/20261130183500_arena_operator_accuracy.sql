do $mig$ declare src text:=pg_get_functiondef('public.agc_arena_match(text,jsonb)'::regprocedure);
begin
src:=replace(src,'''latestActivity'',','''operatorStats'',(select coalesce(jsonb_agg(to_jsonb(v)),''[]'') from (
 select x.member actor,count(*) filter(where l.kind=''credit'') correct,count(*) filter(where l.kind=''score'' and l.stage=3) flags,count(*) filter(where l.kind=''wrong'' and l.stage is null) bad_flags,count(*) filter(where l.kind=''wrong'' and l.stage is not null) bad_answers,count(*) filter(where l.kind=''hint'') hints
 from arena2035.member x left join arena2035.log l on x.event=l.event and x.team=l.team and x.member=l.actor where x.event=ev.id and x.team=person.team group by x.member)v),''latestActivity'',');
execute src;
end $mig$;