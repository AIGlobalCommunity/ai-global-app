do $m$ declare src text:=pg_get_functiondef('public.agc_arena_match(text,jsonb)'::regprocedure);
begin
src:=replace(src,'if ev.config->>''scoreVersion''=''2'' and m is distinct', $body$if action in ('answer','flag','hint') and exists(select from arena2035.log where event=ev.id and actor=u and request_id=(data->>'request')::uuid) then return jsonb_build_object('replayed',true);end if;
 if action='flag' and exists(select from arena2035.log where team=person.team and mission=m and stage=3 and kind='score') then return jsonb_build_object('completed',true);end if;
 if ev.config->>'scoreVersion'='2' and m is distinct$body$);
execute src;
end $m$;
create or replace function arena2035.board(e uuid) returns jsonb language sql stable set search_path='' as $$
with totals as (
 select t.id,t.slot,t.name,coalesce(sum(l.points),0) points,coalesce(sum(greatest(0,l.points)),0) plus,coalesce(sum(least(0,l.points)),0) minus,
 count(*) filter(where kind='score') stages,count(*) filter(where kind='score' and stage=3) solved,max(created) filter(where kind='score') last_score,max(created) filter(where l.points<>0) reached
 from arena2035.team t left join arena2035.log l on l.team=t.id and l.kind in('score','wrong','hint','adjust') where t.event=e group by t.id
), rules as(select config from arena2035.event where id=e)
select coalesce(jsonb_agg(to_jsonb(r) order by pos),'[]') from (
 select totals.*,row_number() over(order by points desc,case when config->>'scoreVersion'='2' then minus end desc,
 case when config->>'scoreVersion'='2' or coalesce(config->>'tie','missions')<>'time' then solved end desc,
 case when config->>'scoreVersion'='2' then reached else last_score end asc nulls last,slot) pos from totals cross join rules
) r $$;