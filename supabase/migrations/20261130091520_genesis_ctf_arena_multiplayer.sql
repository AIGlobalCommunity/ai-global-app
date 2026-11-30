create schema arena2035;
revoke all on schema arena2035 from public,anon,authenticated;
create table arena2035.organizer(member uuid primary key references auth.users);
create table arena2035.event(id uuid primary key default gen_random_uuid(),host uuid not null references auth.users,title text not null,mode text not null check(mode in ('SOLO CTF','TEAM CTF','TOURNAMENT','TEAM TRAINING','QUALIFICATION','EXAM ARENA')),config jsonb not null,teams int not null check(teams between 1 and 32),seats int not null check(seats between 1 and 5),start_at timestamptz not null,deadline timestamptz,paused_at timestamptz,state text not null default 'lobby',join_code uuid not null unique default gen_random_uuid(),invite_until timestamptz not null,closed boolean not null default false,spectator uuid not null unique default gen_random_uuid(),missions int[] not null);
create table arena2035.team(id uuid primary key default gen_random_uuid(),event uuid not null references arena2035.event,slot int not null,name text not null,code uuid unique default gen_random_uuid(),unique(event,slot),unique(event,id));
create table arena2035.member(event uuid not null,member uuid not null references auth.users,team uuid not null,nick text not null,role text not null default 'Operator',ready boolean not null default false,joined timestamptz not null default now(),seen timestamptz not null default now(),primary key(event,member),foreign key(event,team) references arena2035.team(event,id));
create table arena2035.instance(team uuid not null references arena2035.team,mission int not null,secret uuid not null default gen_random_uuid(),primary key(team,mission));
create table arena2035.log(id bigint generated always as identity primary key,event uuid not null references arena2035.event,team uuid,actor uuid,mission int,stage int,kind text not null,points int not null default 0,detail text,created timestamptz not null default clock_timestamp(),request_id uuid);
create unique index arena_request on arena2035.log(event,actor,request_id) where request_id is not null;
create unique index arena_score_once on arena2035.log(team,mission,stage) where kind='score';
create unique index arena_credit_once on arena2035.log(team,mission,stage,actor) where kind='credit';
create unique index arena_hint_once on arena2035.log(team,mission,stage) where kind='hint';
create index arena_event_feed on arena2035.log(event,id desc);
create index arena_actor_rate on arena2035.log(event,actor,created desc);
create index arena_team_members on arena2035.member(team,joined);
create table arena2035.assignment(team uuid references arena2035.team,mission int,member uuid not null,primary key(team,mission));
create table arena2035.template(id uuid primary key default gen_random_uuid(),host uuid not null,title text not null,settings jsonb not null);
create table arena2035.evidence(member_id uuid,event uuid,mission int,stage int,framework text,element_id text,facet text,weight int,difficulty int,assistance text,hints int[],created timestamptz default now(),primary key(member_id,event,mission,stage,framework,element_id));
do $$ declare r record; begin for r in select tablename from pg_tables where schemaname='arena2035' loop execute format('alter table arena2035.%I enable row level security',r.tablename); end loop; end $$;
create table public.agc_arena_pulse(event uuid primary key references arena2035.event, revision bigint not null default 0, touched timestamptz not null default now());
alter table public.agc_arena_pulse enable row level security;
revoke all on public.agc_arena_pulse from public,anon,authenticated;
grant select on public.agc_arena_pulse to authenticated;
create function public.agc_arena_observes(p_event uuid) returns boolean language sql stable security definer set search_path='' as $$select exists(select from arena2035.member where member=auth.uid() and event=p_event) or exists(select from arena2035.event where id=p_event and host=auth.uid())$$;
revoke all on function public.agc_arena_observes(uuid) from public,anon;
grant execute on function public.agc_arena_observes(uuid) to authenticated;
create policy arena_pulse_read on public.agc_arena_pulse for select to authenticated using(public.agc_arena_observes(event));
alter publication supabase_realtime add table public.agc_arena_pulse;
create function arena2035.case_data(m int,s uuid) returns jsonb language sql immutable strict set search_path='' as $$ select case when m between 23 and 25 then agc_ctf_private.finale_case(m,s::text) when m between 26 and 28 then agc_ctf_private.shadow_case(m,s::text) end $$;
create function arena2035.board(e uuid) returns jsonb language sql stable set search_path='' as $$
with totals as(select t.id,t.slot,t.name,coalesce(sum(l.points),0) points,count(*) filter(where kind='score') stages,count(*) filter(where kind='score' and stage=3) solved,max(created) filter(where kind='score') last_score from arena2035.team t left join arena2035.log l on l.team=t.id and l.kind in('score','wrong','hint','adjust') where t.event=e group by t.id)
select coalesce(jsonb_agg(to_jsonb(r) order by pos),'[]') from(select *,row_number() over(order by points desc,solved desc,last_score asc nulls last,slot) pos from totals) r $$;
create function arena2035.catalog() returns jsonb language sql stable set search_path='' as $$select jsonb_agg(jsonb_build_object('id',mission,'title',title,'difficulty',difficulty,'category',(array['Analiza binarna','AI Security','Incident Response','OT Security','Network Security','Data Privacy'])[mission-22]) order by mission) from agc_ctf_private.operation_catalog where ready and mission between 23 and 28$$;

create function public.agc_arena_match(action text, data jsonb default '{}') returns jsonb language plpgsql security definer set search_path='' as $$
#variable_conflict use_column
declare u uuid:=auth.uid(); ev arena2035.event%rowtype; person arena2035.member%rowtype; tm arena2035.team%rowtype; host boolean; guest boolean; cfg jsonb; ids int[]; n int; cap int; j int; m int; st int; next_stage int; pts int; diff int; hints int[]; sec uuid; req uuid; body text; flag text; result jsonb:='{}'; pack jsonb; msg text; target uuid; is_first boolean; captain boolean; now_at timestamptz:=clock_timestamp();
begin
if action='spectate' then
 select * into strict ev from arena2035.event where spectator=(data->>'code')::uuid and config->>'publicBoard'='true';
 return jsonb_build_object('title',ev.title,'state',case when ev.state='running' and ev.deadline<=now_at then 'ended' else ev.state end,'deadline',ev.deadline,'missions',ev.missions,'board',arena2035.board(ev.id),'history',(select coalesce(jsonb_agg(to_jsonb(z) order by id),'[]') from(select id,team,kind,mission,stage,points,created,case when kind='notice' then detail end notice from arena2035.log where event=ev.id and kind in ('score','adjust','wrong','hint','notice') order by id desc limit 256) z));
end if;
if u is null then raise exception 'Zaloguj się lub wybierz wejście gościnne'; end if;
select is_anonymous into strict guest from auth.users where id=u;
if action='home' then return jsonb_build_object('organizer',exists(select from arena2035.organizer where member=u),'catalog',arena2035.catalog(),'templates',(select coalesce(jsonb_agg(to_jsonb(s)),'[]') from(select title,settings from arena2035.template where host=u) s),'events',(select coalesce(jsonb_agg(to_jsonb(s)),'[]') from(select e.id,e.title,e.mode,e.state from arena2035.event e where e.host=u or exists(select from arena2035.member x where x.event=e.id and x.member=u) order by e.start_at desc limit 100)s),'publicEvents',(select coalesce(jsonb_agg(to_jsonb(s)),'[]') from(select title,join_code from arena2035.event where not closed and state='lobby' and invite_until>now_at and config->>'listed'='true' limit 100)s)); end if;
if action='create' then
 if guest or not exists(select from arena2035.organizer where member=u) then raise exception 'Wymagane uprawnienia organizatora';end if;
 cfg:=data->'config';if jsonb_typeof(cfg) is distinct from 'object' or length(cfg::text)>12000 then raise exception 'Niepoprawna konfiguracja';end if;
 n:=(cfg->>'teams')::int;cap:=(cfg->>'seats')::int;
 if cfg->>'mode' in ('SOLO CTF','EXAM ARENA') then cap:=1;end if;
 select array_agg(distinct v::int order by v::int) into ids from jsonb_array_elements_text(cfg->'missions') v;
 if coalesce(cardinality(ids),0)=0 or exists(select from unnest(ids) a where not exists(select from jsonb_array_elements(arena2035.catalog()) c where (c->>'id')::int=a)) then raise exception 'Wybierz dopuszczone misje';end if;
 if coalesce((cfg->>'minutes')::int,0) not between 1 and 1440 or coalesce(length(trim(cfg->>'title')),0) not between 1 and 100 then raise exception 'Sprawdź nazwę i czas';end if;
 foreach body in array array['first','timeBonus','hintPenalty','wrongPenalty'] loop if coalesce((cfg->>body)::int,0) not between 0 and 500 then raise exception 'Limit premii lub kary';end if;end loop;
 insert into arena2035.event(host,title,mode,config,teams,seats,start_at,invite_until,missions) values(u,trim(cfg->>'title'),cfg->>'mode',cfg,n,cap,coalesce((cfg->>'start')::timestamptz,now_at),greatest(now_at,coalesce((cfg->>'start')::timestamptz,now_at))+interval '7 days',ids) returning * into ev;
 insert into arena2035.team(event,slot,name) select ev.id,i,'Drużyna '||i from generate_series(1,n)i;
 insert into public.agc_arena_pulse(event) values(ev.id);
 if cfg->>'template'='true' then insert into arena2035.template(host,title,settings) values(u,ev.title,cfg);end if;
 insert into arena2035.log(event,actor,kind) values(ev.id,u,'create');
 return jsonb_build_object('id',ev.id);
end if;
if action in ('invite','join') then
 select * into tm from arena2035.team where code=(data->>'code')::uuid;
 select * into strict ev from arena2035.event where join_code=(data->>'code')::uuid or id=tm.event for update;
 if ev.closed or ev.state<>'lobby' or ev.invite_until<=now_at or (guest and coalesce(ev.config->>'guests','false')<>'true') then raise exception 'Zaproszenie niedostępne';end if;
 if action='invite' then return jsonb_build_object('title',ev.title,'team',tm.id,'rules',ev.config->>'rules','teams',(select jsonb_agg(jsonb_build_object('id',t.id,'name',t.name,'free',ev.seats-(select count(*) from arena2035.member x where x.team=t.id)) order by slot) from arena2035.team t where event=ev.id and (tm.id is null or t.id=tm.id)));end if;
 if not exists(select from arena2035.member where event=ev.id and member=u) then
 select t.* into tm from arena2035.team t where t.event=ev.id and (coalesce(tm.id,(data->>'team')::uuid) is null or t.id=coalesce(tm.id,(data->>'team')::uuid)) and (select count(*) from arena2035.member x where x.team=t.id)<ev.seats order by (select count(*) from arena2035.member x where x.team=t.id),slot limit 1;
 if tm.id is null then raise exception 'Brak wolnego miejsca';end if;
 body:=trim(data->>'nick');if coalesce(length(body),0) not between 1 and 32 then raise exception 'Podaj pseudonim';end if;
 insert into arena2035.member(event,member,team,nick) values(ev.id,u,tm.id,body);
 insert into arena2035.log(event,team,actor,kind) values(ev.id,tm.id,u,'join');end if;
 update public.agc_arena_pulse set revision=revision+1,touched=now_at where event=ev.id and touched<=now_at-interval '2 seconds';
 return jsonb_build_object('id',ev.id);
end if;
if action in ('state','history','report','stats') then select * into strict ev from arena2035.event where id=(data->>'id')::uuid;
else select * into strict ev from arena2035.event where id=(data->>'id')::uuid for update;end if;
host:=ev.host=u;select * into person from arena2035.member where event=ev.id and member=u;
if not host and person.member is null then raise exception 'Brak dostępu';end if;
if ev.state='running' and ev.deadline<=now_at then ev.state:='ended';end if;
if action='state' then
 return jsonb_build_object('id',ev.id,'title',ev.title,'config',ev.config,'mode',ev.mode,'host',host,'me',u,'team',person.team,'state',ev.state,'start',ev.start_at,'deadline',ev.deadline,'paused',ev.paused_at,'closed',ev.closed,'seats',ev.seats,'missions',ev.missions,'catalog',arena2035.catalog(),'join_code',case when host then ev.join_code end,'spectator',case when host and ev.config->>'publicBoard'='true' then ev.spectator end,
 'teams',(select jsonb_agg(jsonb_build_object('id',t.id,'slot',slot,'name',name,'code',case when host then code end) order by slot) from arena2035.team t where event=ev.id),
 'members',(select coalesce(jsonb_agg(jsonb_build_object('nick',nick,'role',role,'id',case when host or team=person.team then member end,'team',team,'ready',ready,'online',seen>now_at-interval '75 seconds') order by joined,member),'[]') from arena2035.member where event=ev.id),
 'board',case when host or coalesce(ev.config->>'ranking','true')='true' then arena2035.board(ev.id) end,
 'chat',(select coalesce(jsonb_agg(to_jsonb(s) order by id),'[]') from(select id,detail,created,kind,(select nick from arena2035.member where event=ev.id and member=l.actor) nick from arena2035.log l where event=ev.id and (kind='notice' or kind='chat' and team=person.team) order by id desc limit 35)s),
 'assignments',(select coalesce(jsonb_agg(to_jsonb(a)),'[]') from arena2035.assignment a where team=person.team),
 'mine',(select coalesce(jsonb_agg(to_jsonb(s)),'[]') from(select mission,stage,kind,points from arena2035.log where event=ev.id and actor=u and kind in('credit','wrong','hint') order by id)s));
end if;
if action in ('history','report') then
 return jsonb_build_object('events',(select coalesce(jsonb_agg(to_jsonb(s) order by id desc),'[]') from(select id,team,mission,stage,kind,points,created,case when host or actor=u or team=person.team then (select nick from arena2035.member where event=ev.id and member=l.actor) end nick,case when kind in ('adjust','notice') then detail end detail from arena2035.log l where event=ev.id and id<coalesce((data->>'before')::bigint,9223372036854775807) and kind<>'chat' and (host or actor=u or team=person.team or (ev.config->>'ranking'='true' and kind='score') or kind='notice') order by id desc limit 250)s),
 'evidence',(select coalesce(jsonb_agg(to_jsonb(z)-'member_id'),'[]') from arena2035.evidence z where event=ev.id and member_id=u));
end if;
if action='stats' then
return jsonb_build_object(
'cells',(select coalesce(jsonb_agg(to_jsonb(s)),'[]') from(select team,mission,count(*) filter(where kind='score') stages,sum(points) filter(where kind in('score','wrong','hint')) points,count(*) filter(where kind='wrong') errors,count(*) filter(where kind='hint') hints,count(*) filter(where kind='credit') credits from arena2035.log where event=ev.id and mission is not null and (host or team=person.team or ev.config->>'ranking'='true') group by team,mission)s),
'players',(select coalesce(jsonb_agg(to_jsonb(s) order by points desc),'[]') from(select x.team,x.nick,coalesce(sum(l.points) filter(where kind in('credit','hint','wrong')),0) points,count(*) filter(where kind='credit') credits,count(*) filter(where kind='wrong') errors,count(*) filter(where kind='hint') hints from arena2035.member x left join arena2035.log l on l.event=x.event and l.actor=x.member where x.event=ev.id and (host or x.team=person.team or ev.config->>'ranking'='true') group by x.team,x.member,x.nick)s),
'series',(select coalesce(jsonb_agg(to_jsonb(s) order by bucket),'[]') from(select team,date_bin(make_interval(mins=>greatest(1,ceil((ev.config->>'minutes')::numeric/60)::int)),created,ev.start_at) bucket,sum(points) delta from arena2035.log where event=ev.id and kind in('score','wrong','hint','adjust') and (host or team=person.team or ev.config->>'ranking'='true') group by team,bucket)s),
'competencies',(select coalesce(jsonb_agg(to_jsonb(s)),'[]') from(select x.team,case when v.framework='ecsf' then 'ECSF' else left(v.element_id,1) end axis,count(distinct v.element_id) total from arena2035.evidence v join arena2035.member x on x.event=v.event and x.member=v.member_id where v.event=ev.id and (host or x.team=person.team) group by x.team,axis)s));
end if;

if action in ('start','pause','resume','extend','close','end','rotate','revoke','notice','adjust','move','edit') then
 if not host then raise exception 'Tylko organizator';end if;
 case action
 when 'start' then if ev.state<>'lobby' or now_at<ev.start_at then raise exception 'Start poza oknem';end if;update arena2035.event set state='running',closed=true,deadline=now_at+make_interval(mins=>(config->>'minutes')::int) where id=ev.id;
 when 'close' then update arena2035.event set closed=true where id=ev.id;
 when 'pause' then if ev.state<>'running' then raise exception 'Turniej nie trwa';end if; update arena2035.event set state='paused',paused_at=now_at where id=ev.id;
 when 'resume' then if ev.state<>'paused' then raise exception 'Brak pauzy';end if;update arena2035.event set deadline=deadline+(now_at-paused_at),paused_at=null,state='running' where id=ev.id;
 when 'extend' then n:=(data->>'minutes')::int;if ev.state not in ('running','paused') or n is null or n not between 1 and 240 then raise exception 'Niepoprawne przedłużenie';end if;update arena2035.event set deadline=deadline+make_interval(mins=>n) where id=ev.id;
 when 'end' then update arena2035.event set state='ended',closed=true where id=ev.id;
 when 'rotate','revoke' then if ev.state<>'lobby' then raise exception 'Tylko lobby';end if;update arena2035.event set join_code=gen_random_uuid(),invite_until=case when action='rotate' then greatest(now_at,start_at)+interval '7 days' else now_at end where id=ev.id;update arena2035.team set code=gen_random_uuid() where event=ev.id;
 when 'notice','adjust' then msg:=trim(data->>'text');if coalesce(length(msg),0) not between 1 and 600 then raise exception 'Podaj komunikat lub uzasadnienie';end if;if action='adjust' then select * into strict tm from arena2035.team where event=ev.id and id=(data->>'team')::uuid;pts:=(data->>'points')::int;if pts is null or abs(pts)>10000 then raise exception 'Limit korekty';end if;end if;
 when 'move' then if ev.state<>'lobby' then raise exception 'Zmiana składu tylko w lobby';end if;select * into strict tm from arena2035.team where event=ev.id and id=(data->>'team')::uuid;if (select count(*) from arena2035.member where team=tm.id)>=ev.seats then raise exception 'Brak miejsca';end if;update arena2035.member set team=tm.id,ready=false where event=ev.id and member=(data->>'member')::uuid;
 when 'edit' then if ev.state<>'lobby' then raise exception 'Edycja tylko w lobby';end if;body:=trim(data->>'title');if coalesce(length(body),0) not between 1 and 100 then raise exception 'Nazwa';end if;update arena2035.event set title=body,config=config||jsonb_build_object('title',body,'rules',left(data->>'rules',4000)) where id=ev.id;
 end case;
 insert into arena2035.log(event,actor,team,kind,points,detail,request_id) values(ev.id,u,tm.id,action,coalesce(pts,0),coalesce(msg,left((data-'id')::text,1000)),(data->>'request')::uuid);
else
 if person.member is null then raise exception 'Dołącz do drużyny';end if;
 if action='heartbeat' then update arena2035.member set seen=now_at where event=ev.id and member=u and seen<now_at-interval '20 seconds';return result;end if;
 if action in ('ready','leave') then if ev.state<>'lobby' then raise exception 'Tylko w lobby';end if;
 if action='ready' then update arena2035.member set ready=coalesce((data->>'ready')::bool,false),seen=now_at where event=ev.id and member=u;
 else delete from arena2035.assignment where team=person.team and member=u;delete from arena2035.member where event=ev.id and member=u;end if;
 elsif action='chat' then
 msg:=trim(data->>'text');if coalesce(length(msg),0) not between 1 and 500 or exists(select from arena2035.log where actor=u and event=ev.id and kind='chat' and created>now_at-interval '1 second') then raise exception 'Sprawdź wiadomość lub odczekaj sekundę';end if;
 insert into arena2035.log(event,team,actor,kind,detail) values(ev.id,person.team,u,'chat',msg);
 elsif action in ('assign','role','teamname') then
 select member=u into captain from arena2035.member where team=person.team order by joined,member limit 1;
 if not captain then raise exception 'Tylko kapitan';end if;
 if action='teamname' then body:=trim(data->>'text');if coalesce(length(body),0) not between 1 and 40 then raise exception 'Nazwa';end if;update arena2035.team set name=body where id=person.team;
 else select member into strict target from arena2035.member where team=person.team and member=(data->>'member')::uuid;
 if action='role' then body:=trim(data->>'text');if coalesce(length(body),0) not between 1 and 40 then raise exception 'Rola';end if;update arena2035.member set role=body where member=target and event=ev.id;
 else m:=(data->>'mission')::int;if m is null or not(m=any(ev.missions)) then raise exception 'Misja';end if;insert into arena2035.assignment values(person.team,m,target) on conflict(team,mission) do update set member=excluded.member;end if;end if;
 elsif action in ('open','answer','flag','hint') then
 if ev.state<>'running' then raise exception 'Turniej nie przyjmuje zgłoszeń';end if;
 m:=(data->>'mission')::int;if m is null or not(m=any(ev.missions)) then raise exception 'Misja poza turniejem';end if;
 insert into arena2035.instance values(person.team,m,gen_random_uuid()) on conflict do nothing;
 select secret into strict sec from arena2035.instance where team=person.team and mission=m;
 pack:=arena2035.case_data(m,sec);flag:='GENESIS{'||left(encode(sha256(convert_to(sec::text||':flag','UTF8')),'hex'),24)||'}';
 select coalesce(max(stage),0)+1 into next_stage from arena2035.log where event=ev.id and team=person.team and mission=m and kind='credit' and actor=u;
 if action='open' then return jsonb_build_object('files',pack->'files','next',next_stage,'flag',case when next_stage=4 then flag end,'completed',exists(select from arena2035.log where team=person.team and mission=m and stage=3 and kind='score'));end if;
 req:=(data->>'request')::uuid;if req is null then raise exception 'Brak identyfikatora żądania';end if;
 if exists(select from arena2035.log where event=ev.id and actor=u and request_id=req) then return jsonb_build_object('replayed',true);end if;
 if (select count(*) from arena2035.log where event=ev.id and actor=u and kind='wrong' and created>now_at-interval '30 seconds')>=10 then raise exception 'Zbyt wiele prób. Odczekaj 30 sekund';end if;
 st:=(data->>'stage')::int;
 select difficulty into strict diff from agc_ctf_private.operation_catalog where mission=m;
 if action='hint' then
 if coalesce(ev.config->>'hints','false')<>'true' or st is null or st not between 1 and 4 then raise exception 'Podpowiedź niedostępna';end if;
 if st>1 and not exists(select from arena2035.log where team=person.team and mission=m and kind='hint' and stage=st-1) then raise exception 'Wybierz poprzedni poziom';end if;
 insert into arena2035.log(event,team,actor,mission,stage,kind,points,request_id) values(ev.id,person.team,u,m,st,'hint',-coalesce((ev.config->>'hintPenalty')::int,0),req) on conflict do nothing;
 result:=jsonb_build_object('hint',('[["Sprawdź oznaczenia wierszy w frame.txt. Kolejność wydruku różni się od kolejności transmisji, a jeden wiersz służy odbiornikowi do kontroli.","Otwórz decoder.txt i odszukaj opis A, B oraz P. Skopiuj osobno A i B, zachowując wszystkie kropki. Początkowe zera też zajmują miejsce w bajcie.","Zamień X na 1, a kropki na 0. Dla każdego wiersza zsumuj wagi z decoder.txt tam, gdzie stoi 1. Wyniki pozwolą odczytać dwie litery z tabeli ASCII.","Porównaj kolumny A i B parami. XOR daje 1 tylko przy różnych bitach. Porównaj osiem wyników z P z frame.txt, bo nawet czytelny tekst może mieć błędną kontrolę. Do raportu przenieś identyfikator FRAME."],["Przeczytaj mandate.txt jak zlecenie od dyżurnego. Najpierw ustal, ile błędnych alarmów zespół może przyjąć. Sama liczba trafień nie rozstrzyga wyboru.","W validation.csv każdy wiersz odpowiada osobnemu progowi tej samej próby. Porównaj FP z budżetem z mandate.txt. Tylko wiersze mieszczące się w budżecie przechodzą dalej.","Wśród dopuszczalnych wierszy wybierz największe TP. W tym samym wierszu odczytaj kolejno TP, FP i FN. FP obciąża dyżur, FN oznacza incydenty przeoczone przez model.","Odejmij FP wybranego progu od budżetu. Połącz ID próby z mandate.txt, próg i pozostały zapas w raporcie. PILOT oznacza próbę pod nadzorem, HOLD oznacza brak dopuszczalnego wariantu."],["W dispatch.txt ustal, które meldunki dotyczą jednego produkcyjnego przekaźnika. Kierownik zmiany potrzebuje chronologii tego zasobu. Sam najpóźniejszy meldunek może pochodzić z ćwiczenia.","W meldunkach odczytaj zasób i minutę UTC. Odłóż LAB, uporządkuj pozostałe dwa chronologicznie. Numer meldunku identyfikuje dowód, czas wyznacza kolejność.","Odejmij minutę utraty sygnału od minuty potwierdzenia izolacji. W handover.txt sprawdź różnicę między CONTAINED i RESTORED. Status musi odpowiadać ostatniemu potwierdzonemu faktowi z produkcji.","Przeczytaj końcówkę meldunku o izolacji. Jeśli wynik produkcyjnego testu nadal oczekuje, w handover.txt znajdź jego właściciela i czynność do wykonania. Raport ma pozwolić następnej zmianie podjąć pracę bez ponownej analizy całego dziennika."],["W topologia.txt odszukaj tory oznaczone PROD. Ścieżkę czytaj od czujnika przez przełącznik aż do szafy. Różne nazwy przełączników nie przesądzają o niezależności zasilania.","Porównaj ostatni element obu ścieżek PROD. Pomiń DEMO, ponieważ zmiana jego zasilania nie poprawi dostępności odczytów z hali.","W okno.txt sprawdź, który tor dyspozytor dopuszcza do przełączenia. Zachowaj kolejność A i B w wykazie przełączników, aby obsługa wiedziała, którego dotyczy zmiana.","Zestaw identyfikator toru dopuszczonego do prac z wolną szafą wskazaną w oknie. Wpisz je do raportu z decyzją ROZDZIEL. Drugi tor ma utrzymać telemetrię w trakcie prac."],["W pomiary.csv zacznij od pierwszego okna. Kolumna odbior to dane przychodzące, a wysylka to maksymalna obsługa w tym samym oknie. Pamięć zajmują dane pozostające po obsłudze.","W warunki.txt znajdź stan początkowy. W każdym wierszu dodaj odbior do poprzedniego stanu i odejmij wysylka. Gdy wynik jest ujemny, kolejka ma zero MiB.","Zachowaj wszystkie trzy wyniki. Wybierz największy i zapisz numer jego okna. Ostatni odczyt może już pokazywać opróżnianie kolejki i prowadzić do zbyt małego zamówienia.","Do szczytu dodaj rezerwę z warunki.txt. Porównaj tę sumę z listą modułów i wybierz pierwszy wystarczający. Zapas raportowany na końcu to pojemność modułu pomniejszona o wyliczone minimum."],["W umowa.txt odczytaj cel i nazwę odbiorcy. Minimalny zestaw danych musi wystarczyć do wykonania właśnie tego zadania. Nawet poprawne kolumny mogą trafić do niewłaściwego podmiotu.","W projekty.csv porównaj odbiorcę każdego projektu z umową. Dwa projekty adresowane do tego samego partnera trzeba jeszcze rozróżnić według zawartości.","Rozdziel listy pól po znaku + i porównaj jak zbiory. Kolejność kolumn jest obojętna. W nadmiarowym projekcie pozostanie jedno pole, którego partner nie potrzebuje.","Dla etapu drugiego podaj ID odrzuconego projektu i dokładną nazwę nadmiarowego pola. W końcowej decyzji wróć do zatwierdzonego ID oraz odbiorcy z umowy. RELEASE pozwala wydać tylko tę wersję eksportu."]]'::jsonb)->(m-23)->>(st-1));
 else
 body:=left(trim(data->>'answer'),512);if action='answer' and (st is distinct from next_stage or st not between 1 and 3) then raise exception 'Odśwież aktualny etap';end if;
 if action='flag' and next_stage<>4 then raise exception 'Ukończ trzy etapy';end if;
 if body is null or body<>(case when action='flag' then flag else pack->'answers'->>(st-1) end) then
 insert into arena2035.log(event,team,actor,mission,stage,kind,points,request_id) values(ev.id,person.team,u,m,st,'wrong',-coalesce((ev.config->>'wrongPenalty')::int,0),req);result:=jsonb_build_object('accepted',false);
 else
 if action='answer' then
 pts:=diff*100/3;
 select coalesce(array_agg(stage order by stage),'{}') into hints from arena2035.log where team=person.team and mission=m and kind='hint';
 insert into arena2035.log(event,team,actor,mission,stage,kind,points,request_id) values(ev.id,person.team,u,m,st,'credit',case when st=3 then diff*100-2*pts else pts end,req);
 if not guest and ev.config->>'passport'='true' and exists(select from auth.users where id=u and email_confirmed_at is not null) then
 insert into arena2035.evidence select u,ev.id,m,st,framework,element_id,facet,weight,difficulty,case when cardinality(hints)>0 then 'assisted' else 'independent' end,hints,now_at from agc_ctf_private.assessment_stage_map sm where sm.mission=m and sm.stage=st and sm.assessment_version=1 on conflict do nothing;
 end if;
 else st:=3;pts:=diff*100-2*(diff*100/3);
 if not exists(select from arena2035.log where event=ev.id and mission=m and stage=3 and kind='score') then pts:=pts+coalesce((ev.config->>'first')::int,0);end if;
 pts:=pts+floor(coalesce((ev.config->>'timeBonus')::int,0)*least(1,extract(epoch from ev.deadline-now_at)/(60*(ev.config->>'minutes')::int)))::int;end if;
 if action='flag' or st<3 then insert into arena2035.log(event,team,actor,mission,stage,kind,points,request_id) values(ev.id,person.team,u,m,st,'score',pts,case when action='flag' then req end) on conflict do nothing;end if;
 result:=jsonb_build_object('accepted',true,'flag',case when action='answer' and st=3 then flag end);
 end if;end if;
 else raise exception 'Nieznana operacja';end if;
end if;
update public.agc_arena_pulse set revision=revision+1,touched=now_at where event=ev.id and touched<=now_at-interval '2 seconds';
return result;
end $$;
revoke all on function public.agc_arena_match(text,jsonb) from public;
grant execute on function public.agc_arena_match(text,jsonb) to anon,authenticated;
revoke all on all functions in schema arena2035 from public,anon,authenticated;

CREATE OR REPLACE FUNCTION public.agc_ctf_competency_progress()
 RETURNS jsonb
 LANGUAGE plpgsql
 SECURITY DEFINER
 SET search_path TO ''
AS $function$
declare me uuid:=auth.uid();
begin
if me is null or not exists(select 1 from auth.users u where u.id=me and not u.is_anonymous) then raise exception 'Zaloguj się'; end if;
return coalesce((select jsonb_agg(to_jsonb(t)) from (select framework,element_id as id,least(100,sum(w)) as progress,least(100,sum(i)) as independent_progress,case when sum(i)>0 then 'independent' when bool_or(assisted) then 'assisted' else 'unknown' end as assistance from (select framework,element_id,facet,max(weight) w,max(case when assistance='independent' then weight else 0 end) i,bool_or(assistance='assisted') assisted from (select framework,element_id,facet,weight,assistance,member_id from agc_ctf_private.assessment_stage_evidence where member_id=me union all select framework,element_id,facet,weight,assistance,member_id from arena2035.evidence where member_id=me) proof group by framework,element_id,facet) f group by framework,element_id) t),'[]'::jsonb);
end $function$
;
