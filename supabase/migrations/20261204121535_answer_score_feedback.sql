-- Keep the verdict and the booked point change in the same RPC transaction.
do $migration$
declare d text; original text; fn regprocedure; call_expr text;
begin
 fn:='agc_ctf_private.campaign_score(integer,integer,boolean)'::regprocedure;
 d:=pg_get_functiondef(fn);
 if strpos(d,'calculated_pts,rid);')=0 then raise exception 'Campaign ledger contract changed'; end if;
 execute replace(d,'calculated_pts,rid);',$s$calculated_pts,rid);
 perform set_config('genesis.answer_delta',delta::text,true);$s$);

 foreach fn in array array['public.agc_ctf(text,integer,text)'::regprocedure,
 'public.agc_ctf_foundation(text,text)'::regprocedure,'public.agc_ctf_signal_stage(text,integer,text)'::regprocedure,
 'public.agc_ctf_operation_stage(integer,text,integer,text)'::regprocedure,'public.agc_ctf_lab(text,integer,text)'::regprocedure] loop
  d:=pg_get_functiondef(fn);
  call_expr:=substring(d from 'return (agc_ctf_private[.][^;]+);');
  if call_expr is null then raise exception 'Unexpected RPC %',fn;end if;
  d:=replace(d,'begin perform','declare verdict jsonb; begin perform');
  execute replace(d,'return '||call_expr||';',format($s$
   perform set_config('genesis.answer_delta','',true);
   verdict:=%s;
   return verdict || jsonb_build_object('scoreDelta',coalesce(nullif(current_setting('genesis.answer_delta',true),'')::int,0),
    'scoredAttempt',nullif(current_setting('genesis.answer_delta',true),'') is not null);$s$,call_expr));
 end loop;

 fn:='public.genesis_single_mission(integer,integer,text,integer,boolean,uuid)'::regprocedure;
 d:=pg_get_functiondef(fn);
 if strpos(d,'''penalty'',-penalty,')=0 then raise exception 'Unexpected Single contract';end if;
 execute replace(d,'''penalty'',-penalty,',$s$'penalty',-penalty,
  'scoreDelta',penalty+case when not p.completed and (res->>'completed')::boolean then 1000 else 0 end,$s$);

 fn:='agc_ctf_private.agc_ctf_arena(text,integer,text)'::regprocedure;
 d:=pg_get_functiondef(fn);
 if strpos(d,'if p_action=''submit'' then')=0 or strpos(d,'return jsonb_build_object(''solved'',rec.solved);')=0 then raise exception 'Unexpected legacy Single contract';end if;
 d:=replace(d,'declare me uuid','declare was_solved boolean; earned int:=0; me uuid');
 d:=replace(d,'if p_action=''submit'' then','if p_action=''submit'' then was_solved:=rec.solved;');
 execute replace(d,'return jsonb_build_object(''solved'',rec.solved);',$s$
 if rec.solved and not was_solved then
  select 1000-case when agc_ctf_private.is_tester(me) then 0 else
   coalesce((select 200*h.hint::int+500*h.review::int from agc_ctf_private.arena_assistance h
   where h.member_id=me and h.mission=p_mission),0) end into earned;
 end if;
 return jsonb_build_object('solved',rec.solved,'scoreDelta',earned,'scoredAttempt',not was_solved);$s$);

 fn:='public.agc_arena_match(text,jsonb)'::regprocedure;
 d:=pg_get_functiondef(fn);
 original:=d;
 d:=replace(d,'body:=left(trim(data->>''answer''),512);',$s$
 select coalesce(max(id),0) into feedback_start from arena2035.log where team=person.team and mission=m;
 body:=left(trim(data->>'answer'),512);$s$);
 if original=d then raise exception 'Unknown Multi handler';end if;
 d:=regexp_replace(d,'(?i)\mdeclare\M','declare feedback_start bigint;');
 d:=replace(d,'''delta'',0,''due'',0','''delta'',0,''scoreDelta'',0,''due'',0');
 execute replace(d,E'\nreturn result;\nend',$s$
 if feedback_start is not null and result ? 'accepted' then
  result:=result||jsonb_build_object('scoreDelta',(select coalesce(sum(points),0) from arena2035.log
   where team=person.team and mission=m and id>feedback_start and xmin=pg_current_xact_id()::xid
   and kind in ('score','wrong','adjust')));
 end if;
 return result;
end$s$);
end $migration$;
