-- Return only the signed-in player's own net score alongside each Single mission.
create or replace function public.genesis_single_cases()
 returns jsonb language sql security definer set search_path='' as $f$
 with me as (select auth.uid() member),
 errors as (
  select a.mission,sum(a.points) points
  from agc_ctf_private.single_attempts a join me on me.member=a.member
  where not a.accepted group by a.mission
 ),
 copies as (
  select a.mission,sum(a.points) points
  from agc_ctf_private.solo_integrity a join me on me.member=a.member
  where a.mode='bin' group by a.mission
 )
 select jsonb_agg((c-'answers'-'questions'-'review'-'result') || jsonb_build_object(
   'step',coalesce(p.step,0),'completed',coalesce(p.completed,false),
   'missionPoints',case when p.completed then 1000 else 0 end + coalesce(e.points,0) + coalesce(s.points,0)
 ) order by n)
 from jsonb_array_elements(agc_ctf_private.genesis_single_cases()) with ordinality t(c,n)
 cross join me
 left join agc_ctf_private.bin_progress p on p.member=me.member and p.mission=n
 left join errors e on e.mission=n
 left join copies s on s.mission=n;
$f$;
