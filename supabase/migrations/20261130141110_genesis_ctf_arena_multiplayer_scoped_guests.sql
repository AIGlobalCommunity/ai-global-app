create table arena2035.guest_session (
 id uuid primary key default gen_random_uuid(), event uuid not null references arena2035.event,
 digest bytea not null unique, expires_at timestamptz not null, created timestamptz not null default now(),
 redeemed boolean not null default false
);
alter table arena2035.guest_session enable row level security;
create index guest_event_created on arena2035.guest_session(event,created);
-- A tournament participant may have either a GoTrue identity or a scoped guest identity.
alter table arena2035.member drop constraint member_member_fkey;
create function arena2035.check_member_identity() returns trigger language plpgsql set search_path='' as $$
begin
 if not exists(select from auth.users where id=new.member) and not exists(select from arena2035.guest_session where id=new.member and event=new.event and not redeemed) then raise exception 'Nieznana tożsamość uczestnika';end if;
 return new;
end $$;
revoke all on function arena2035.check_member_identity() from public,anon,authenticated;
create trigger member_identity before insert or update of member,event on arena2035.member for each row execute function arena2035.check_member_identity();
do $edit$
declare src text:=pg_get_functiondef('public.agc_arena_match(text,jsonb)'::regprocedure);
old_line text:='select is_anonymous into strict guest from auth.users where id=u;';
begin
 if strpos(src,old_line)=0 then raise exception 'Unexpected Arena identity check';end if;
 src:=replace(src, '(guest and coalesce(ev.config->>''guests'',''false'')<>''true'')', '(guest and (coalesce(ev.config->>''guests'',''false'')<>''true'' or ev.mode=''EXAM ARENA''))');
 execute replace(src,old_line,$code$select is_anonymous into guest from auth.users where id=u;
 if not found then
   if current_setting('arena2035.scoped_guest',true) is distinct from u::text then raise exception 'Nieznana sesja';end if;
   guest:=true;
 end if;$code$);
end $edit$;

create function public.agc_arena_guest(action text,data jsonb default '{}') returns jsonb
language plpgsql security definer set search_path='' as $fn$
declare ev arena2035.event%rowtype; g arena2035.guest_session%rowtype; invite_team uuid; bearer text;
 account uuid:=auth.uid(); result jsonb; old_sub text:=current_setting('request.jwt.claim.sub',true); old_claims text:=current_setting('request.jwt.claims',true);
begin
 if action in('preview','enroll') then
   select id into invite_team from arena2035.team where code=(data->>'code')::uuid;
   select * into strict ev from arena2035.event e where e.join_code=(data->>'code')::uuid or e.id=(select event from arena2035.team where id=invite_team) for update;
   if ev.closed or ev.state<>'lobby' or ev.invite_until<=now() or ev.config->>'guests' is distinct from 'true' or ev.mode='EXAM ARENA' then raise exception 'Turniej wymaga konta lub zapisy są zamknięte';end if;
   if action='preview' then
     return jsonb_build_object('title',ev.title,'rules',ev.config->>'rules','team',invite_team,'teams',(select jsonb_agg(jsonb_build_object('id',t.id,'name',t.name,'free',ev.seats-(select count(*) from arena2035.member p where p.team=t.id)) order by slot) from arena2035.team t where t.event=ev.id and (invite_team is null or invite_team=t.id)));
   end if;
   if (select count(*) from arena2035.guest_session where event=ev.id and created>now()-interval '1 hour')>=2*ev.teams*ev.seats+20 then raise exception 'Limit nowych sesji turnieju';end if;
   bearer:=replace(gen_random_uuid()::text,'-','')||replace(gen_random_uuid()::text,'-','');
   insert into arena2035.guest_session(event,digest,expires_at) values(ev.id,sha256(convert_to(bearer,'UTF8')),greatest(now(),ev.start_at)+interval '30 days') returning * into g;
   if exists(select from auth.users where id=g.id) then raise exception 'Powtórz dołączenie';end if;
 elsif action in('state','stats','history','report','ready','leave','chat','assign','role','teamname','heartbeat','open','answer','flag','hint','redeem') then
   if length(coalesce(data->>'session',''))<>64 then raise exception 'Sesja gościa niedostępna';end if;
   select * into strict g from arena2035.guest_session where digest=sha256(convert_to(data->>'session','UTF8')) and not redeemed and expires_at>now() and event=(data->>'id')::uuid for update;
   if action='redeem' then
     if account is null or not exists(select from auth.users where id=account and email_confirmed_at is not null and not is_anonymous) then raise exception 'Zaloguj się zweryfikowanym kontem';end if;
     perform 1 from arena2035.event where id=g.event for update;
     if exists(select from arena2035.member where event=g.event and member=account) or not exists(select from arena2035.member where event=g.event and member=g.id) then raise exception 'Łączenie wymaga jednej aktywnej tożsamości w turnieju';end if;
     update arena2035.member set member=account where event=g.event and member=g.id;
     update arena2035.assignment set member=account where member=g.id and team in(select id from arena2035.team where event=g.event);
     update arena2035.log set actor=account where event=g.event and actor=g.id;
     update arena2035.evidence set member_id=account where event=g.event and member_id=g.id;
     update arena2035.guest_session set redeemed=true where id=g.id;
     insert into arena2035.log(event,actor,kind) values(g.event,account,'guest_linked');
     return jsonb_build_object('id',g.event);
   end if;
 else raise exception 'Operacja poza sesją gościa';end if;
 perform set_config('arena2035.scoped_guest',g.id::text,true);
 perform set_config('request.jwt.claim.sub',g.id::text,true);
 perform set_config('request.jwt.claims',jsonb_build_object('sub',g.id,'role','anon','is_anonymous',true)::text,true);
 result:=public.agc_arena_match(case when action='enroll' then 'join' else action end,(data-'session')||jsonb_build_object('id',g.event));
 perform set_config('request.jwt.claim.sub',coalesce(old_sub,''),true);
 perform set_config('request.jwt.claims',coalesce(old_claims,''),true);
 perform set_config('arena2035.scoped_guest','',true);
 if action='enroll' then result:=result||jsonb_build_object('session',bearer);end if;
 if action='leave' then update arena2035.guest_session set redeemed=true where id=g.id;end if;
 return result;
end $fn$;
revoke all on function public.agc_arena_guest(text,jsonb) from public;
grant execute on function public.agc_arena_guest(text,jsonb) to anon,authenticated;