-- Immediate maintenance stop. Keep tournament evidence, score history and campaign data.
begin;
revoke execute on function public.agc_arena_match(text,jsonb) from public,anon,authenticated;
revoke execute on function public.agc_arena_guest(text,jsonb) from public,anon,authenticated;
update arena2035.event set state='paused',paused_at=clock_timestamp() where state='running';
commit;
-- After restoring a validated release, grant execute on public.agc_arena_match(text,jsonb) to anon,authenticated.
-- Hosts resume individual events and the server shifts their deadlines.
