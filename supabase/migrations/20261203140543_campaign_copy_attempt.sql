create function public.genesis_campaign_copy_attempt(p_mission integer,p_event uuid)
returns integer language plpgsql security definer set search_path='' as $$
declare member uuid:=auth.uid();
begin
 perform agc_ctf_private.require_mode('campaign');
 if p_event is null or member is null then raise exception 'Brak sesji'; end if;
 perform pg_advisory_xact_lock(731971);
 if not exists(select from agc_ctf_private.progress where member_id=member and mission=p_mission and not solved) then return 0; end if;
 if exists(select from agc_ctf_private.campaign_score_ledger where member_id=member and mission=p_mission and stage=-1 and created>clock_timestamp()-interval '10 seconds') then return 0; end if;
 insert into agc_ctf_private.campaign_score_ledger(member_id,mission,stage,accepted,basis,rate,attempt,points,calculated,request_id)
 values(member,p_mission,-1,false,10,100,1,-10,10,'copy:'||p_event) on conflict do nothing;
 return case when found then -10 else 0 end;
end $$;
revoke all on function public.genesis_campaign_copy_attempt(integer,uuid) from public,anon;
grant execute on function public.genesis_campaign_copy_attempt(integer,uuid) to authenticated;
do $patch$
declare def text:=pg_get_functiondef('agc_ctf_private.agc_ctf_help(integer,text)'::regprocedure);
 needle text:='where p.member_id=me and p.solved),0))';
begin
 if strpos(def,needle)=0 then raise exception 'Nieznana wersja punktacji'; end if;
 execute replace(def,needle,'where p.member_id=me and p.solved),0)+coalesce((select sum(points) from agc_ctf_private.campaign_score_ledger where member_id=me and stage=-1),0))');
end $patch$;
