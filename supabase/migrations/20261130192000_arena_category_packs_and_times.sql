alter table arena2035.instance add column opened_at timestamptz;
alter table arena2035.instance alter column opened_at set default clock_timestamp();
create function arena2035.unlocked(e uuid,t uuid) returns setof integer language sql stable set search_path='' as $$
 with items as(select (j->>'id')::int id,case j->>'category' when 'Analiza binarna' then 'Reverse Engineering' when 'Incident Response' then 'Blue Team' when 'OT Security' then 'Network Security' when 'Data Privacy' then 'Miscellaneous' else j->>'category' end cat from arena2035.event ev cross join lateral jsonb_array_elements(arena2035.catalog()) j where ev.id=e and (j->>'id')::int=any(ev.missions)),
 packs as(select *, (row_number() over(partition by cat order by id)-1)/10 pack from items),
 counts as(select cat,pack,count(*) filter(where exists(select from arena2035.log l where l.team=t and l.mission=p.id and kind='score' and stage=3)) solved from packs p group by cat,pack)
 select id from packs p where not exists(select from counts c where c.cat=p.cat and c.pack<p.pack and c.solved<7)
$$;
revoke all on function arena2035.unlocked(uuid,uuid) from public,anon,authenticated;
do $$ declare src text:=pg_get_functiondef('public.agc_arena_match(text,jsonb)'::regprocedure);begin
if strpos(src,'''missionStatus'',')=0 or strpos(src,'if ev.config->>''assignmentLock''')=0 then raise exception 'Unexpected RPC';end if;
src:=replace(src,'''missionStatus'',','''unlocked'',array(select arena2035.unlocked(ev.id,person.team)),''missionStatus'',');
src:=replace(src,'''mission'',m_id,''stages''','''mission'',m_id,''started'',(select opened_at from arena2035.instance where team=person.team and mission=m_id),''finished'',(select created from arena2035.log where team=person.team and mission=m_id and kind=''score'' and stage=3),''finisher'',(select x.nick from arena2035.log l join arena2035.member x on x.event=l.event and x.member=l.actor where l.team=person.team and l.mission=m_id and l.kind=''score'' and l.stage=3),''stages''');
src:=replace(src,'if ev.config->>''assignmentLock''','if ev.config->>''missionMode''=''independent'' and m not in(select arena2035.unlocked(ev.id,person.team)) then raise exception ''Ukończ 7 zadań z poprzedniego pakietu'';end if;
 if ev.config->>''assignmentLock''');
execute src;end $$;