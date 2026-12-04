-- Freeze historical deductions and charge 35% of the mission reward on future Single errors.
alter table agc_ctf_private.single_attempts alter column points drop expression;
alter table agc_ctf_private.single_attempts add constraint single_attempt_points_valid
 check ((accepted and points=0) or (not accepted and points<0));

do $migration$
declare d text:=pg_get_functiondef('public.genesis_single_mission(integer,integer,text,integer,boolean,uuid)'::regprocedure);
begin
 if strpos(d,'penalty integer:=0;')=0
 or strpos(d,'insert into agc_ctf_private.single_attempts(member,mission,request,stage,accepted)')=0
 or strpos(d,$old$p_step,(res->>'accepted')::boolean)$old$)=0
 or strpos(d,'then 1000 else 0 end')=0 then
  raise exception 'Unexpected Single scoring contract';
 end if;
 d:=replace(d,'penalty integer:=0;','mission_value constant integer:=1000; wrong_rate constant integer:=35; penalty integer:=0;');
 d:=replace(d,'insert into agc_ctf_private.single_attempts(member,mission,request,stage,accepted)',
  'insert into agc_ctf_private.single_attempts(member,mission,request,stage,accepted,points)');
 d:=replace(d,$old$p_step,(res->>'accepted')::boolean)$old$,$new$p_step,(res->>'accepted')::boolean,
    case when (res->>'accepted')::boolean then 0 else -ceil(mission_value*wrong_rate/100.0)::int end)$new$);
 d:=replace(d,'then 1000 else 0 end','then mission_value else 0 end');
 execute d;
end $migration$;
