do $m$ declare src text:=pg_get_functiondef('public.agc_arena_match(text,jsonb)'::regprocedure);begin
if strpos(src,$a$if action='state' then
 result:=$a$)=0 then raise exception 'Nieznana wersja areny';end if;
execute replace(src,$a$if action='state' then
 result:=$a$,$b$if data ? 'archiveTeam' then
 if not host or not arena2035.can_export() or ev.state<>'ended' or action not in ('state','history','stats') then raise exception 'Podgląd dostępny tylko dla administratora archiwum' using errcode='42501';end if;
 select id into strict person.team from arena2035.team where event=ev.id and id=(data->>'archiveTeam')::uuid;
 host:=false;
end if;
if action='state' then
 result:=$b$);end $m$;