create table agc_ctf_private.campaign_score_ledger(
 id bigint generated always as identity primary key,member_id uuid not null,mission integer not null,stage integer not null,
 accepted boolean not null,basis integer not null,rate integer not null,attempt integer not null,points integer not null,
 calculated integer not null,request_id text,created timestamptz not null default clock_timestamp()
);
alter table agc_ctf_private.campaign_score_ledger enable row level security;
revoke all on agc_ctf_private.campaign_score_ledger from public,anon,authenticated;
create unique index campaign_score_success on agc_ctf_private.campaign_score_ledger(member_id,mission,stage) where accepted;
create unique index campaign_score_request on agc_ctf_private.campaign_score_ledger(member_id,request_id) where request_id is not null;
create index campaign_score_attempt on agc_ctf_private.campaign_score_ledger(member_id,mission,stage,created);
create function agc_ctf_private.campaign_score(m integer,step integer,ok boolean) returns void language plpgsql set search_path='' as $$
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
 percentage:=least(3,tries+1)*5+case when step=0 then 5 else 0 end;
 calculated_pts:=ceil((case when step=0 then base_pts else part end)*percentage/100.0);
 select coalesce(-sum(points),0) into spent from agc_ctf_private.campaign_score_ledger where member_id=who and mission=m and not accepted;
 delta:=-least(calculated_pts,greatest(0,base_pts-spent));
end if;
insert into agc_ctf_private.campaign_score_ledger(member_id,mission,stage,accepted,basis,rate,attempt,points,calculated,request_id)
values(who,m,step,ok,case when step=0 then base_pts else part end,percentage,tries+1,delta,calculated_pts,rid);
end $$;
revoke all on function agc_ctf_private.campaign_score(integer,integer,boolean) from public,anon,authenticated;
do $migration$ declare spec record; src text;
begin for spec in select * from(values
 ('agc_ctf_foundation(text,text)','if accepted then s:=','perform agc_ctf_private.campaign_score(1,s+1,accepted); if accepted then s:='),
 ('agc_ctf_signal_stage(text,integer,text)','if accepted then','perform agc_ctf_private.campaign_score(2,s+1,accepted); if accepted then'),
 ('agc_ctf_operation_stage(integer,text,integer,text)','if accepted then','perform agc_ctf_private.campaign_score(p_mission,s+1,accepted); if accepted then'),
 ('agc_ctf_lab(text,integer,text)','update agc_ctf_private.lab_state set stage=case','perform agc_ctf_private.campaign_score(p_mission,next_stage,coalesce(ok,false)); update agc_ctf_private.lab_state set stage=case'),
 ('agc_ctf(text,integer,text)','update agc_ctf_private.progress set last_attempt','if not rec.solved then perform agc_ctf_private.campaign_score(p_mission,0,coalesce(trim(p_answer)=code,false)); end if; update agc_ctf_private.progress set last_attempt'),
 ('agc_ctf(text,integer,text)','if p_action=''status'' then','if p_action=''status'' then')
 )t(signature,needle,addition) loop
 src:=pg_get_functiondef(('public.'||spec.signature)::regprocedure);
 if strpos(src,spec.needle)=0 then raise exception 'Unexpected campaign version %',spec.signature;end if;
 execute replace(src,spec.needle,spec.addition);
 end loop;
end $migration$;
create function public.agc_campaign_score_summary() returns jsonb language sql stable security definer set search_path='' as $$
 select coalesce(jsonb_agg(to_jsonb(s) order by mission),'[]') from (
 select mission,sum(greatest(points,0)) earned,sum(least(points,0)) penalties,greatest(0,sum(points)) net from agc_ctf_private.campaign_score_ledger where member_id=auth.uid() group by mission
 )s $$;
revoke all on function public.agc_campaign_score_summary() from public,anon;
grant execute on function public.agc_campaign_score_summary() to authenticated;