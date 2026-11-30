create table arena2035.room_request (
 id uuid primary key default gen_random_uuid(), requester uuid not null,
 contact text not null, message text not null, created_at timestamptz not null default now(),
 check(length(contact) between 3 and 254),check(length(message) between 5 and 1500)
);
create index room_request_user_time on arena2035.room_request(requester,created_at desc);
alter table arena2035.room_request enable row level security;
revoke all on arena2035.room_request from public,anon,authenticated;
create function public.agc_arena_room_requests(action text, data jsonb default '{}') returns jsonb
language plpgsql security definer set search_path='' as $f$
declare u uuid:=auth.uid(); addr text:=btrim(data->>'contact'); msg text:=btrim(data->>'message');
begin
if u is null then raise exception 'Zaloguj się, aby wysłać zgłoszenie';end if;
if action='list' then
 if not exists(select from arena2035.organizer where member=u) then raise exception 'Tylko administrator';end if;
 return (select coalesce(jsonb_agg(to_jsonb(r) order by created_at desc),'[]') from (select id,contact,message,created_at from arena2035.room_request where created_at<coalesce((data->>'before')::timestamptz,'infinity') order by created_at desc limit 50) r);
elsif action='request' then
 if addr is null or length(addr)>254 or addr !~ '^[A-Za-z0-9._%+-]+@[A-Za-z0-9.-]+\.[A-Za-z]{2,}$' or coalesce(length(msg),0) not between 5 and 1500 then raise exception 'Podaj poprawny e-mail i opis (5–1500 znaków)';end if;
 perform pg_advisory_xact_lock(hashtextextended(u::text,0));
 if exists(select from arena2035.room_request where requester=u and created_at>now()-interval '10 minutes') then raise exception 'Kolejną prośbę można wysłać po 10 minutach';end if;
 insert into arena2035.room_request(requester,contact,message) values(u,addr,msg);return '{"ok":true}';
end if;raise exception 'Nieznana operacja';end $f$;
revoke all on function public.agc_arena_room_requests(text,jsonb) from public,anon;
grant execute on function public.agc_arena_room_requests(text,jsonb) to authenticated;
notify pgrst,'reload schema';