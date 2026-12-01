alter table arena2035.member add column mission_entered_at timestamptz;
create function arena2035.track_mission_entry() returns trigger language plpgsql set search_path='' as $f$
begin
if new.selected_mission is distinct from old.selected_mission then
new.mission_entered_at:=case when new.selected_mission is not null then clock_timestamp() end;
end if;return new;
end $f$;
create trigger track_mission_entry before update of selected_mission on arena2035.member for each row execute function arena2035.track_mission_entry();
do $m$ declare src text:=pg_get_functiondef('public.agc_arena_match(text,jsonb)'::regprocedure);begin
if strpos(src,$old$'id',x.member,'nick',x.nick,'online',x.seen$old$)=0 then raise exception 'Missing operator projection';end if;
execute replace(src,$old$'id',x.member,'nick',x.nick,'online',x.seen$old$,$new$'id',x.member,'nick',x.nick,'entered',x.mission_entered_at,'online',x.seen$new$);end $m$;