-- A single rule for incorrect training stages, including role paths and future operations.
-- Preserve the existing calculation for final flags, copy entries, caps and historical scores.
CREATE OR REPLACE FUNCTION agc_ctf_private.campaign_score(m integer, step integer, ok boolean)
 RETURNS void
 LANGUAGE plpgsql
 SET search_path TO ''
AS $function$
declare who uuid:=auth.uid(); base_pts integer; part integer; count_steps integer:=case when m in (1,2) then 5 else 3 end;
tries integer; last_error timestamptz; seconds integer; percentage integer:=0; calculated_pts integer; delta integer; spent integer;
rid text:=nullif(current_setting('request.headers',true),'')::jsonb->>'x-genesis-attempt';
begin
if rid is not null and length(rid)>64 then raise exception 'Nieprawidłowa próba';end if;
if rid is not null and exists(select from agc_ctf_private.campaign_score_ledger where member_id=who and request_id=rid) then raise exception 'Próba została już rozliczona. Odśwież stan misji';end if;
select difficulty*100 into strict base_pts from agc_ctf_private.operation_catalog where mission=m;
part:=base_pts/(count_steps+1);
select count(*),max(created) into tries,last_error from agc_ctf_private.campaign_score_ledger where member_id=who and mission=m and stage=step and not accepted;
seconds:=case when tries>=10 then 300 when tries=5 then 60 when tries=3 then 15 else 0 end;
if last_error+make_interval(secs=>seconds)>clock_timestamp() then raise exception 'Blokada odpowiedzi do %',last_error+make_interval(secs=>seconds);end if;
if ok then delta:=case when step=0 then base_pts-part*count_steps else part end;calculated_pts:=delta;
else
 percentage:=case when step=0 then least(3,tries+1)*5+5 else 30 end;
 calculated_pts:=ceil((case when step=0 then base_pts else part end)*percentage/100.0);
 select coalesce(-sum(points),0) into spent from agc_ctf_private.campaign_score_ledger where member_id=who and mission=m and not accepted;
 delta:=-least(calculated_pts,greatest(0,base_pts-spent));
end if;
insert into agc_ctf_private.campaign_score_ledger(member_id,mission,stage,accepted,basis,rate,attempt,points,calculated,request_id)
values(who,m,step,ok,case when step=0 then base_pts else part end,percentage,tries+1,delta,calculated_pts,rid);
 perform set_config('genesis.answer_delta',delta::text,true);
end $function$
;
