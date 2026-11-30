alter table arena2035.member add column if not exists blocked boolean not null default false;
do $migration$
declare src text:=pg_get_functiondef('public.agc_arena_match(text,jsonb)'::regprocedure);
begin
if strpos(src,$old$'Drużyna '||i from generate_series$old$)=0 then raise exception 'Nieoczekiwana wersja funkcji';end if;
src:=replace(src,$old$'Drużyna '||i from generate_series$old$,$new$coalesce(nullif(btrim(cfg->'teamNames'->>(i-1)),''),'Drużyna '||i) from generate_series$new$);
if strpos(src,$old$ insert into arena2035.team(event,slot,name)$old$)=0 then raise exception 'Nieoczekiwana wersja funkcji';end if;
src:=replace(src,$old$ insert into arena2035.team(event,slot,name)$old$,$new$ if cfg ? 'teamNames' then
 if jsonb_typeof(cfg->'teamNames') <> 'array' then raise exception 'Nieprawidłowe nazwy drużyn'; end if;
 if jsonb_array_length(cfg->'teamNames')<>n or exists(select from jsonb_array_elements(cfg->'teamNames') v where jsonb_typeof(v)<>'string' or length(btrim(v#>>'{}')) not between 1 and 40) or (select count(distinct lower(btrim(value))) from jsonb_array_elements_text(cfg->'teamNames'))<>n then raise exception 'Podaj różne nazwy drużyn (1–40 znaków)';end if;
 end if;
 insert into arena2035.team(event,slot,name)$new$);
if strpos(src,$old$if not host and person.member is null$old$)=0 then raise exception 'Nieoczekiwana wersja funkcji';end if;
src:=replace(src,$old$if not host and person.member is null$old$,$new$if not host and person.blocked then raise exception 'Administrator zablokował Twój dostęp do turnieju'; end if;
if not host and person.member is null$new$);
if strpos(src,$old$'role',role,'id',case when host$old$)=0 then raise exception 'Nieoczekiwana wersja funkcji';end if;
src:=replace(src,$old$'role',role,'id',case when host$old$,$new$'role',role,'blocked',case when host then blocked end,'id',case when host$new$);
if strpos(src,$old$'adjust','move','edit') then$old$)=0 then raise exception 'Nieoczekiwana wersja funkcji';end if;
src:=replace(src,$old$'adjust','move','edit') then$old$,$new$'adjust','move','edit','block','unblock') then$new$);
if strpos(src,$old$ when 'move' then$old$)=0 then raise exception 'Nieoczekiwana wersja funkcji';end if;
src:=replace(src,$old$ when 'move' then$old$,$new$ when 'block','unblock' then
 target:=(data->>'member')::uuid;
 if target=ev.host then raise exception 'Organizator prowadzi ten turniej'; end if;
 update arena2035.member set blocked=(action='block') where event=ev.id and member=target;
 if not found then raise exception 'Nie znaleziono uczestnika'; end if;
 when 'move' then$new$);
execute src;
end $migration$;