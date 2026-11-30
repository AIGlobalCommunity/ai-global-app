do $mig$ declare src text:=pg_get_functiondef('public.agc_ctf_arena_help(integer,text)'::regprocedure);begin
if strpos(src,'if p_action=''status'' then')=0 then raise exception 'Unknown status';end if;
execute replace(src,'if p_action=''status'' then',$body$if p_action='ranking' then
return (with scores as (
 select p.member_id,count(*) started,count(*) filter(where p.solved) solved,coalesce(sum(case when agc_ctf_private.is_tester(p.member_id) then 1000 else 1000-200*coalesce(h.hint::int,0)-500*coalesce(h.review::int,0) end) filter(where p.solved),0) points
 from agc_ctf_private.arena_progress p left join agc_ctf_private.arena_assistance h using(member_id,mission) group by p.member_id
), ranked as(select rank() over(order by points desc) pos,points,started,solved,s.member_id=me mine,coalesce(case when pr.show_nick_publicly then nullif(pr.handle,'') end,'Gracz '||left(md5(s.member_id::text),8)) nick from scores s left join public.agc_profiles pr on pr.id=s.member_id)
select coalesce(jsonb_agg(to_jsonb(r) order by pos,nick),'[]') from ranked r);
end if;
if p_action='status' then$body$);
end $mig$;