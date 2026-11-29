create table if not exists agc_ctf_private.career_selection(member_id uuid primary key,framework text not null check(framework in ('nice','ecsf')),role_id text not null,updated_at timestamptz not null default now());
alter table agc_ctf_private.career_selection enable row level security;
revoke all on agc_ctf_private.career_selection from public,anon,authenticated;
create or replace function public.agc_ctf_career(p_action text,p_framework text default '',p_role text default '',p_elements text[] default '{}') returns jsonb language plpgsql security definer set search_path='' as $$
declare me uuid:=auth.uid(); result jsonb; begin
if me is null or coalesce((auth.jwt()->>'is_anonymous')::boolean,false) then raise exception 'Zaloguj się'; end if;
if p_action='save' then
if p_framework not in ('nice','ecsf') or length(p_role) not between 1 and 100 then raise exception 'Nieprawidłowa rola';end if;
insert into agc_ctf_private.career_selection(member_id,framework,role_id) values(me,p_framework,p_role) on conflict(member_id) do update set framework=excluded.framework,role_id=excluded.role_id,updated_at=now();
elsif p_action not in ('get','recommend') then raise exception 'Nieznana akcja';end if;
if cardinality(p_elements)>3000 then raise exception 'Za dużo elementów';end if;
select coalesce(jsonb_agg(to_jsonb(q) order by q.potential desc,q.mission),'[]'::jsonb) into result from (select m.mission,sum(m.weight) potential,count(distinct m.element_id) elements from agc_ctf_private.assessment_stage_map m where m.framework=p_framework and m.element_id=any(p_elements) and not exists(select 1 from jsonb_array_elements(public.agc_ctf_competency_progress()) x where x->>'framework'=m.framework and x->>'id'=m.element_id and (x->>'progress')::numeric>=100) group by m.mission) q;
return jsonb_build_object('selection',(select jsonb_build_object('framework',framework,'role_id',role_id) from agc_ctf_private.career_selection where member_id=me),'recommendations',result,'exam_available',false);
end $$;
revoke all on function public.agc_ctf_career(text,text,text,text[]) from public,anon;
grant execute on function public.agc_ctf_career(text,text,text,text[]) to authenticated;