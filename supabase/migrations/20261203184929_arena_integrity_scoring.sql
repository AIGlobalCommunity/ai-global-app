-- Existing tournaments keep the scoring rules selected at creation.
alter table arena2035.event add column integrity_penalties boolean not null default false;
alter table arena2035.event alter column integrity_penalties set default true;
do $multi$
declare fn regprocedure;d text;
begin
 foreach fn in array array['arena2035.board(uuid)'::regprocedure,'arena2035.team_scores(uuid,uuid)'::regprocedure,'public.agc_arena_match(text,jsonb)'::regprocedure] loop
 d:=pg_get_functiondef(fn);
 d:=replace(replace(d,'''score'',''wrong''','''score'',''copy'',''wrong'''),'''score'',''adjust''','''score'',''copy'',''adjust''');
 if fn='public.agc_arena_match(text,jsonb)'::regprocedure then
 d:=replace(d,'(''open'',''answer'',''flag'',''hint'')','(''open'',''answer'',''flag'',''hint'',''copy'')');
 d:=replace(d,'if action=''open'' then return jsonb_build_object(''files''','if action=''open'' then return jsonb_build_object(''integrity'',ev.integrity_penalties,''files''');
 d:=replace(d,'if action=''hint'' then'||chr(10)||' if coalesce(ev.config', $copy$
 if action='copy' then
 if not ev.integrity_penalties or person.team is null or person.blocked or
 (ev.config->>'missionMode'='independent' and person.selected_mission is distinct from m) or
 exists(select from arena2035.log where team=person.team and mission=m and stage=3 and kind='score') then return jsonb_build_object('points',0);end if;
 if exists(select from arena2035.log where event=ev.id and actor=u and mission=m and kind='copy' and created>now_at-interval '10 seconds') then return jsonb_build_object('points',0);end if;
 select coalesce(sum(penalty_due),0),greatest(0,coalesce(sum(points) filter(where kind in('score','copy','wrong','hint','adjust')),0)) into booked,available_pts from arena2035.log where team=person.team and mission=m;
 due:=least(10,greatest(0,base_points-booked));pts:=least(due,available_pts);
 insert into arena2035.log(event,team,actor,mission,kind,points,request_id,penalty_due,detail) values(ev.id,person.team,u,m,'copy',-pts,req,due,'Próba skopiowania materiałów misji');
 return jsonb_build_object('points',-pts,'pending',due-pts);
 end if;
 if action='hint' then
 if coalesce(ev.config$copy$);
 if strpos(d,'if action=''copy'' then')=0 then raise exception 'Unexpected arena implementation';end if;
 end if;
 execute d;
 end loop;
 d:=pg_get_functiondef('public.agc_arena_guest(text,jsonb)'::regprocedure);
 execute replace(d,'''hint'',''redeem''','''hint'',''copy'',''redeem''');
end $multi$;
