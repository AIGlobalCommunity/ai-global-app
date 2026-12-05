begin;
do $audit$
declare u uuid:=gen_random_uuid(); op record; v jsonb; want int; n int:=0; repeat_idx int;
begin
 insert into auth.users(id,is_anonymous,email_confirmed_at) values(u,false,now());
 insert into agc_ctf_private.mode_pass(member_id,mode,expires_at) values(u,'single',now()+interval '1 hour');
 perform set_config('request.jwt.claim.sub',u::text,true);
 perform set_config('request.headers','{}',true);
 for op in select mission,difficulty from agc_ctf_private.operation_catalog where ready order by mission loop
  insert into agc_ctf_private.progress(member_id,mission,secret) values(u,op.mission,md5('uniform-penalty-fixture-'||op.mission));
  if op.mission between 9 and 12 then perform public.agc_ctf_lab('state',op.mission);end if;
  want:=ceil((op.difficulty*100/(case when op.mission in (1,2) then 6 else 4 end))*0.30);
  for repeat_idx in 1..3 loop
   if op.mission between 9 and 12 and repeat_idx>1 then
    update agc_ctf_private.lab_state set last_attempt=now()-interval '2 seconds' where member_id=u and mission=op.mission;
   end if;
   v:=case
    when op.mission=1 then public.agc_ctf_foundation('answer','UNIFORM-PENALTY-INVALID')
    when op.mission=2 then public.agc_ctf_signal_stage('answer',0,'UNIFORM-PENALTY-INVALID')
    when op.mission between 9 and 12 then public.agc_ctf_lab(case when op.mission=10 then 'integrity' else 'sources' end,op.mission,'UNIFORM-PENALTY-INVALID')
    else public.agc_ctf_operation_stage(op.mission,'answer',0,'UNIFORM-PENALTY-INVALID') end;
   if v->>'accepted' is distinct from 'false' or (v->>'scoreDelta')::int is distinct from -want then
    raise exception 'OP% attempt %: expected %, got % (accepted %)',op.mission,repeat_idx,-want,v->>'scoreDelta',v->>'accepted';
   end if;
  end loop;
  n:=n+1;
 end loop;
 if n<64 then raise exception 'Training catalog incomplete: %',n;end if;
 if exists(select from agc_ctf_private.campaign_score_ledger where member_id=u and stage>0 and (rate<>30 or points<>-calculated)) then raise exception 'Wrong training ledger rate';end if;
 perform agc_ctf_private.campaign_score(62,0,false);
 if current_setting('genesis.answer_delta')::int<>-80 then raise exception 'Final flag penalty changed';end if;
 perform agc_ctf_private.campaign_score(62,0,false);
 if current_setting('genesis.answer_delta')::int<>-120 then raise exception 'Final flag penalty changed';end if;
 perform agc_ctf_private.campaign_score(62,2,true);
 if current_setting('genesis.answer_delta')::int<>200 then raise exception 'Correct stage reward changed';end if;
end $audit$;
rollback;
