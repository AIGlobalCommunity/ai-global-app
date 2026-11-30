do $mig$ declare src text:=pg_get_functiondef('public.agc_arena_match(text,jsonb)'::regprocedure);begin
if strpos(src,'select e.id,e.title,e.mode,e.state from arena2035.event e')=0 or strpos(src,'if action=''state'' then')=0 then raise exception 'Unexpected Arena RPC';end if;
src:=replace(src,'select e.id,e.title,e.mode,e.state from arena2035.event e','select e.id,e.title,e.mode,case when e.state=''running'' and e.deadline<=now_at then ''ended'' else e.state end state from arena2035.event e');
src:=replace(src,'if action=''state'' then',$body$if ev.state='ended' and not(host and arena2035.can_export()) and exists(select from arena2035.member am join arena2035.event ae on ae.id=am.event where am.member=u and (ae.state='paused' or ae.state='running' and ae.deadline>now_at)) then raise exception 'Archiwum będzie dostępne po zakończeniu Twojego turnieju';end if;
if action='state' then$body$);
execute src;end $mig$;