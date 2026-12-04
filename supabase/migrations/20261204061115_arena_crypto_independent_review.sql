-- Two-person verification for the rotation and acceptance investigations only.
do $migration$
declare d text:=pg_get_functiondef('public.agc_arena_match(text,jsonb)'::regprocedure);
        anchor text:='select coalesce(max(stage),0)+1 into next_stage from arena2035.log where event=ev.id and team=person.team and mission=m and kind=''credit'' and actor=u;';
begin
 if strpos(d,anchor)=0 or strpos(d,'next_stage int;')=0
    or strpos(d,$old$'next',next_stage,'flag'$old$)=0
    or strpos(d,$old$if action='flag' and next_stage<>4$old$)=0 then
    raise exception 'Unexpected Arena adjudication implementation';
 end if;
 d:=replace(d,'next_stage int;','next_stage int; split_review boolean:=false; review_wait boolean:=false;');
 d:=replace(d,anchor,$change$
 if m in (1003,1004) then
  select coalesce(max(stage),0)+1 into next_stage from arena2035.log
    where event=ev.id and team=person.team and mission=m and kind='credit';
  -- A forced individual assignment and a one-person roster remain playable.
  split_review:=not (coalesce(ev.config->>'assignmentLock','false')='true'
      and exists(select from arena2035.assignment where team=person.team and mission=m))
    and exists(select from arena2035.member x where x.event=ev.id and x.team=person.team
      and x.member<>u and not coalesce(x.blocked,false));
  review_wait:=split_review and next_stage=3 and exists(
    select from arena2035.log where event=ev.id and team=person.team and mission=m
      and stage=2 and kind='credit' and actor=u);
 else
  select coalesce(max(stage),0)+1 into next_stage from arena2035.log
    where event=ev.id and team=person.team and mission=m and kind='credit' and actor=u;
 end if;
 $change$);
 d:=replace(d,$old$'next',next_stage,'flag'$old$,
    $new$'next',next_stage,'splitReview',split_review,'reviewWait',review_wait,'flag'$new$);
 d:=replace(d,$old$if action='flag' and next_stage<>4$old$,$new$
 if action='answer' and review_wait then
  return jsonb_build_object('accepted',false,'reviewWait',true);
 end if;
 if action='flag' and next_stage<>4$new$);
 execute d;
end $migration$;
