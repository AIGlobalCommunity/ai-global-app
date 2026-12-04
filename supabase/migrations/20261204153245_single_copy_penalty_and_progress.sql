-- Charge 25 points for a new confirmed copy attempt in Single only.
alter table agc_ctf_private.solo_integrity alter column points set default -25;
create index if not exists agc_solo_integrity_mission_idx
 on agc_ctf_private.solo_integrity(member,mode,mission,created desc);

do $migration$
declare d text;
begin
 d:=pg_get_functiondef('public.genesis_solo_copy(text,integer,uuid)'::regprocedure);
 if strpos(d,'declare u uuid:=auth.uid();')=0
 or strpos(d,'on conflict do nothing;')=0
 or strpos(d,'return case when found then -10 else 0 end;')=0
 then raise exception 'Unexpected Single copy contract'; end if;
 d:=replace(d,'declare u uuid:=auth.uid();','declare u uuid:=auth.uid(); delta integer;');
 d:=replace(d,'on conflict do nothing;','on conflict do nothing returning points into delta;');
 d:=replace(d,'return case when found then -10 else 0 end;','return coalesce(delta,0);');
 execute d;

 d:=pg_get_functiondef('public.genesis_single_mission(integer,integer,text,integer,boolean,uuid)'::regprocedure);
 if strpos(d,'total_penalty bigint;')=0
 or strpos(d,$old$'wrong',wrong,'penaltyTotal',-total_penalty,'missionPoints'$old$)=0
 or strpos(d,'end+total_penalty);')=0
 then raise exception 'Unexpected Single mission points contract'; end if;
 d:=replace(d,'total_penalty bigint;','total_penalty bigint; copy_delta bigint;');
 d:=replace(d,' return res||jsonb_build_object(',$new$
 select coalesce(sum(points),0) into copy_delta from agc_ctf_private.solo_integrity
  where member=u and mode='bin' and mission=p_mission;
 return res||jsonb_build_object($new$);
 d:=replace(d,$old$'wrong',wrong,'penaltyTotal',-total_penalty,'missionPoints'$old$,
  $new$'wrong',wrong,'penaltyTotal',-total_penalty,'copyPenalty',-copy_delta,'missionPoints'$new$);
 d:=replace(d,'end+total_penalty);','end+total_penalty+copy_delta);');
 execute d;
end $migration$;
