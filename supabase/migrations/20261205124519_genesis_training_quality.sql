create table agc_ctf_private.training_quality (
 member_id uuid not null references auth.users(id) on delete cascade,
 mission integer not null,
 first_at timestamptz not null,
 last_seen timestamptz not null,
 active_seconds integer not null default 0 check(active_seconds between 0 and 86400),
 tab uuid,
 checkpoint timestamptz,
 hint_mask integer not null default 0 check(hint_mask between 0 and 15),
 primary key(member_id,mission)
);
alter table agc_ctf_private.training_quality enable row level security;
revoke all on agc_ctf_private.training_quality from public,anon,authenticated;
create index training_quality_recent on agc_ctf_private.training_quality(first_at,mission);

create function public.genesis_training_quality_activity(p_mission int,p_tab uuid,p_event text) returns boolean
language plpgsql security definer set search_path='' as $f$
declare u uuid:=auth.uid(); t timestamptz:=clock_timestamp();
begin
 if u is null or p_tab is null or p_mission is null or p_event is null or p_event not in ('open','sample','pause') then return false;end if;
 perform agc_ctf_private.require_mode('campaign');
 if agc_ctf_private.is_tester(u) or not exists(
  select 1 from agc_ctf_private.progress p join agc_ctf_private.operation_catalog o using(mission)
  where p.member_id=u and p.mission=p_mission and o.ready and not p.solved
 ) then return false;end if;
 if p_event='open' then
  insert into agc_ctf_private.training_quality(member_id,mission,first_at,last_seen,tab,checkpoint)
  values(u,p_mission,t,t,p_tab,t)
  on conflict(member_id,mission) do update set
   tab=excluded.tab,checkpoint=case when training_quality.tab=excluded.tab then training_quality.checkpoint else excluded.checkpoint end,
   last_seen=greatest(training_quality.last_seen,excluded.last_seen);
 else
  update agc_ctf_private.training_quality q set
   active_seconds=least(86400,q.active_seconds+case
    when t>=q.checkpoint and t<=q.checkpoint+interval '35 seconds' then floor(extract(epoch from (t-q.checkpoint)))::int else 0 end),
   checkpoint=case when p_event='pause' then null else greatest(q.checkpoint,t) end,
   tab=case when p_event='pause' then null else p_tab end,
   last_seen=greatest(q.last_seen,t)
  where q.member_id=u and q.mission=p_mission and q.tab=p_tab and q.checkpoint is not null;
  if not found then return false;end if;
 end if;
 return true;
end $f$;
revoke all on function public.genesis_training_quality_activity(int,uuid,text) from public,anon,authenticated;
grant execute on function public.genesis_training_quality_activity(int,uuid,text) to authenticated;

-- Count distinct levels actually returned before completion, not menu clicks or historical purchases.
create or replace function public.agc_ctf_help(p_mission integer,p_action text) returns jsonb
language plpgsql security definer set search_path='' as $f$
declare answer jsonb; lvl int;
begin
 perform agc_ctf_private.require_mode('campaign');
 answer:=agc_ctf_private.agc_ctf_help(p_mission,p_action);
 if (p_action='hint' or p_action ~ '^hint[1-4]$') and nullif(answer->>'text','') is not null then
  lvl:=case when p_action='hint' then 1 else right(p_action,1)::int end;
  update agc_ctf_private.training_quality q set hint_mask=q.hint_mask | (1<<(lvl-1))
  where q.member_id=auth.uid() and q.mission=p_mission and (q.hint_mask & (1<<(lvl-1)))=0
   and exists(select from agc_ctf_private.progress p where p.member_id=q.member_id and p.mission=q.mission and not p.solved);
 end if;
 return answer;
end $f$;

create function public.genesis_training_quality_report(p_days int default 30) returns jsonb
language plpgsql stable security definer set search_path='' as $f$
declare result jsonb;
begin
 if not arena2035.can_export() then raise exception 'Raport jakości jest dostępny tylko dla zweryfikowanego administratora.' using errcode='42501';end if;
 if p_days is null or p_days not between 7 and 90 then raise exception 'Zakres raportu: 7–90 dni.';end if;
 with measured as (
  select q.mission,q.active_seconds,q.hint_mask,p.solved,
   (not p.solved and greatest(q.last_seen,coalesce(p.last_attempt,q.last_seen))<=now()-interval '24 hours') idle,
   coalesce(e.stage,0) last_stage, bit_count(q.hint_mask::bit(4)) hint_levels
  from agc_ctf_private.training_quality q
  join agc_ctf_private.progress p on p.member_id=q.member_id and p.mission=q.mission
  left join lateral (select max(l.stage) stage from agc_ctf_private.campaign_score_ledger l
   where l.member_id=q.member_id and l.mission=q.mission and l.accepted and l.stage>0) e on true
  where q.first_at>=now()-make_interval(days=>p_days)
 ), per_mission as (
  select mission,count(*) started,count(*) filter(where solved) completed,count(*) filter(where idle) inactive,
   count(*) filter(where hint_mask>0) used_hint,coalesce(sum(hint_levels),0) hint_levels,
   count(*) filter(where solved and active_seconds>0) timed,
   case when count(*) filter(where solved and active_seconds>0)>=5
    then round((percentile_cont(0.5) within group (order by active_seconds) filter(where solved and active_seconds>0))::numeric)::int end median_seconds
  from measured group by mission
 ), exits as (
  select mission,jsonb_object_agg(last_stage::text,total order by last_stage) stages
  from (select mission,last_stage,count(*) total from measured where idle group by mission,last_stage) s group by mission
 )
 select coalesce(jsonb_agg(jsonb_build_object('mission',o.mission,'title',o.title,
  'started',coalesce(m.started,0),'completed',coalesce(m.completed,0),'inactive',coalesce(m.inactive,0),
  'usedHint',coalesce(m.used_hint,0),'hintLevels',coalesce(m.hint_levels,0),'timed',coalesce(m.timed,0),
  'medianSeconds',m.median_seconds,'lastStages',coalesce(e.stages,'{}'::jsonb)) order by o.mission),'[]'::jsonb)
 into result from agc_ctf_private.operation_catalog o
 left join per_mission m using(mission) left join exits e using(mission) where o.ready;
 return jsonb_build_object('days',p_days,'missions',result);
end $f$;
revoke all on function public.genesis_training_quality_report(int) from public,anon,authenticated;
grant execute on function public.genesis_training_quality_report(int) to authenticated;
