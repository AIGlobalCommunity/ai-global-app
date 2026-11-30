alter table arena2035.team add column active_mission integer;
alter table arena2035.log add column penalty_due integer not null default 0, add column settles bigint references arena2035.log(id);
create index arena_penalty_source on arena2035.log(settles) where settles is not null;
create function arena2035.settle_debt() returns trigger language plpgsql set search_path='' as $$
declare debt record; remaining integer:=new.points; paid integer;
begin
 if new.stage=3 then update arena2035.team set active_mission=null where id=new.team and active_mission=new.mission;end if;
 for debt in select l.id,l.actor,l.stage,l.penalty_due+l.points+coalesce((select sum(s.points) from arena2035.log s where s.settles=l.id),0) outstanding from arena2035.log l where l.team=new.team and l.mission=new.mission and l.penalty_due>0 order by l.id loop
 paid:=least(remaining,debt.outstanding);
 if paid>0 then
 insert into arena2035.log(event,team,actor,mission,stage,kind,points,settles,detail) values(new.event,new.team,debt.actor,new.mission,debt.stage,'adjust',-paid,debt.id,'Rozliczenie wcześniejszej kary z wpisu '||debt.id);
 remaining:=remaining-paid;
 end if;
 exit when remaining<=0;
 end loop;
 return new;
end $$;
revoke all on function arena2035.settle_debt() from public,anon,authenticated;
create trigger arena_settle_debt after insert on arena2035.log for each row when(new.kind='score') execute function arena2035.settle_debt();
do $migration$ declare src text:=pg_get_functiondef('public.agc_arena_match(text,jsonb)'::regprocedure);begin
if strpos(src,$old$cfg:=data->'config';$old$)=0 then raise exception 'Arena RPC version mismatch';end if;
src:=replace(src,$old$cfg:=data->'config';$old$,$new$cfg:=(data->'config')||jsonb_build_object('scoreVersion',2);$new$);
if strpos(src,$old$if action='state' then$old$)=0 then raise exception 'Arena RPC version mismatch';end if;
src:=replace(src,$old$if action='state' then$old$,$new$if action='state' then$new$);
if strpos(src,$old$'canExport',host$old$)=0 then raise exception 'Arena RPC version mismatch';end if;
src:=replace(src,$old$'canExport',host$old$,$new$'serverNow',now_at,'activeMission',(select active_mission from arena2035.team where id=person.team),'canExport',host$new$);
if strpos(src,$old$if action='adjust' and data$old$)=0 then raise exception 'Arena RPC version mismatch';end if;
src:=replace(src,$old$if action='adjust' and data$old$,$new$if action='adjust' and ev.state='ended' then raise exception 'Turniej zakończony';end if;
 if action='adjust' and data$new$);
if strpos(src,$old$elsif action in ('open','answer','flag','hint') then$old$)=0 then raise exception 'Arena RPC version mismatch';end if;
src:=replace(src,$old$elsif action in ('open','answer','flag','hint') then$old$,$new$elsif action='launch' then
 if ev.state<>'running' or person.team is null or u is distinct from (select member from arena2035.member where team=person.team order by joined,member limit 1) then raise exception 'Misję uruchamia kapitan podczas turnieju';end if;
 m:=(data->>'mission')::int;
 if m is null or not(m=any(ev.missions)) or exists(select from arena2035.log where team=person.team and mission=m and kind='score' and stage=3) then raise exception 'Misja niedostępna';end if;
 update arena2035.team set active_mission=m where id=person.team and (active_mission is null or active_mission=m);
 if not found then raise exception 'Trwa inna misja';end if;
 elsif action in ('open','answer','flag','hint') then$new$);
if strpos(src,$old$if ev.config->>'assignmentLock'$old$)=0 then raise exception 'Arena RPC version mismatch';end if;
src:=replace(src,$old$if ev.config->>'assignmentLock'$old$,$new$if ev.config->>'scoreVersion'='2' and m is distinct from (select active_mission from arena2035.team where id=person.team) then raise exception 'Kapitan musi uruchomić tę misję';end if;
 if ev.config->>'assignmentLock'$new$);
if strpos(src,$old$body:=left(trim(data->>'answer'),512);$old$)=0 then raise exception 'Arena RPC version mismatch';end if;
src:=replace(src,$old$body:=left(trim(data->>'answer'),512);$old$,$new$body:=left(trim(data->>'answer'),512);
 if action='flag' then st:=null;end if;$new$);
if strpos(src,$old$if body is null or body<>$old$)=0 then raise exception 'Arena RPC version mismatch';end if;
src:=replace(src,$old$if body is null or body<>$old$,$new$if ev.config->>'scoreVersion'='2' then
 select count(*),max(created) into n,locked_at from arena2035.log where team=person.team and mission=m and stage is not distinct from st and kind='wrong';
 lock_seconds:=case when n>=10 then 300 when n=5 then 60 when n=3 then 15 else 0 end;
 if locked_at+make_interval(secs=>lock_seconds)>clock_timestamp() then raise exception 'Blokada drużyny do %',locked_at+make_interval(secs=>lock_seconds);end if;
 end if;
 if body is null or body<>$new$);
if strpos(src,$old$is_first boolean;$old$)=0 then raise exception 'Arena RPC version mismatch';end if;
src:=replace(src,$old$is_first boolean;$old$,$new$locked_at timestamptz; lock_seconds int; penalty_base int; rate int; due int; booked int; available_pts int; is_first boolean;$new$);
if strpos(src,$old$insert into arena2035.log(event,team,actor,mission,stage,kind,points,request_id) values(ev.id,person.team,u,m,st,'wrong',-coalesce((ev.config->>'wrongPenalty')::int,0),req);result:=jsonb_build_object('accepted',false);$old$)=0 then raise exception 'Arena RPC version mismatch';end if;
src:=replace(src,$old$insert into arena2035.log(event,team,actor,mission,stage,kind,points,request_id) values(ev.id,person.team,u,m,st,'wrong',-coalesce((ev.config->>'wrongPenalty')::int,0),req);result:=jsonb_build_object('accepted',false);$old$,$new$if ev.config->>'scoreVersion'='2' then
 n:=n+1;
 rate:=least(3,n)*5+case when st is null then 5 else 0 end;
 penalty_base:=case when st is null then base_points when st=3 then base_points-base_points*weights[1]/(weights[1]+weights[2]+weights[3])-base_points*weights[2]/(weights[1]+weights[2]+weights[3]) else base_points*weights[st]/(weights[1]+weights[2]+weights[3]) end;
 due:=ceil(penalty_base*rate/100.0);
 select coalesce(sum(penalty_due),0),greatest(0,coalesce(sum(points) filter(where kind in('score','wrong','hint','adjust')),0)) into booked,available_pts from arena2035.log where team=person.team and mission=m;
 booked:=least(due,greatest(0,base_points-booked));
 pts:=least(booked,available_pts);
 insert into arena2035.log(event,team,actor,mission,stage,kind,points,request_id,penalty_due,detail) values(ev.id,person.team,u,m,st,'wrong',-pts,req,booked,format('Próba %s · %s%% z %s pkt · obliczono %s · po limicie %s · potrącono %s',n,rate,penalty_base,due,booked,pts));
 result:=jsonb_build_object('accepted',false,'delta',-pts,'due',booked,'attempt',n);
 else
 insert into arena2035.log(event,team,actor,mission,stage,kind,points,request_id) values(ev.id,person.team,u,m,st,'wrong',-coalesce((ev.config->>'wrongPenalty')::int,0),req);result:=jsonb_build_object('accepted',false);
 end if;$new$);
if strpos(src,$old$case when kind in ('adjust','notice') then detail$old$)=0 then raise exception 'Arena RPC version mismatch';end if;
src:=replace(src,$old$case when kind in ('adjust','notice') then detail$old$,$new$case when kind in ('adjust','notice','wrong') then detail$new$);
execute src;
src:=pg_get_functiondef('arena2035.team_scores(uuid,uuid)'::regprocedure);
execute replace(src,'kind=''adjust'' then null','kind=''adjust'' and settles is null then null');
src:=pg_get_functiondef('public.agc_arena_guest(text,jsonb)'::regprocedure);
execute replace(src,'''heartbeat'',''open''','''heartbeat'',''launch'',''open''');
end $migration$;