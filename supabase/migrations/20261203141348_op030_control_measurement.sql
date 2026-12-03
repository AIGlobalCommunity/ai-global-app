create table agc_ctf_private.op030_retest (
 member_id uuid primary key references auth.users(id) on delete cascade,
 first_decision text not null,
 received integer not null check(received between 96 and 100)
);
alter table agc_ctf_private.op030_retest enable row level security;
revoke all on agc_ctf_private.op030_retest from public,anon,authenticated;

do $migration$
declare
 def text:=pg_get_functiondef('agc_ctf_private.agc_ctf_operation_stage(integer,text,integer,text)'::regprocedure);
 needle text:='accepted:=coalesce(trim(p_answer)=expected[s+1],false);';
 result_marker text:='return jsonb_build_object(''stage'',s,''accepted'',accepted,';
 init text:=$init$
 if p_mission=30 and s=2 then
  insert into agc_ctf_private.op030_retest(member_id,first_decision,received)
  values(me,split_part(agc_ctf_private.network_os_case(30,r.secret)->'answers'->>2,'|',3),100-floor(random()*5)::int)
  on conflict(member_id) do nothing;
 end if;
 $init$;
begin
 if strpos(def,needle)=0 or strpos(def,result_marker)=0 or strpos(def,'if p_action=''answer'' and p_stage=s')=0 then raise exception 'Unexpected stage implementation'; end if;
 -- Also initialize for a participant resuming stage two from an earlier release.
 def:=replace(def,'if p_action=''answer'' and p_stage=s',init||'if p_action=''answer'' and p_stage=s');
 def:=replace(def,needle,$check$
 if p_mission=30 then
  if s=1 then expected[2]:=expected[2]||'|'||split_part(expected[3],'|',3);
  elsif s=2 then
   select split_part(expected[3],'|',1)||'|'||split_part(expected[3],'|',2)||'|'||
    case when received>=99 then 'RELEASE' else 'ROLLBACK' end||'|'||(100-received)
    into flag from agc_ctf_private.op030_retest where member_id=me; expected[3]:=flag;
  end if;
 end if;
 $check$||needle);
 def:=replace(def,result_marker,init||$result$
 return jsonb_build_object('retest',(select jsonb_build_object('sent',100,'received',received,'first_decision',first_decision)
 from agc_ctf_private.op030_retest where member_id=me and p_mission=30 and s>=2),'stage',s,'accepted',accepted,$result$);
 execute def;
end $migration$;
do $help$
declare def text:=pg_get_functiondef('agc_ctf_private.agc_ctf_help(integer,text)'::regprocedure);
 needle text:='if p_mission between 26 and 30 then return';
begin
 if strpos(def,needle)=0 then raise exception 'Unexpected help implementation'; end if;
 execute replace(def,needle,$review$
 if p_mission=30 and exists(select from agc_ctf_private.op030_retest where member_id=me) then
  return jsonb_build_object('text',(agc_ctf_private.network_os_case(30,r.secret)->>'review')||
   (select format(E'\nDecyzja wstępna: %s. Kontrola: odebrano %s ze 100. Strata: %s. Raport końcowy: %s|%s|%s|%s.',
    first_decision,received,100-received,split_part(ans,'|',1),split_part(ans,'|',2),
    case when received>=99 then 'RELEASE' else 'ROLLBACK' end,100-received)
    from agc_ctf_private.op030_retest cross join lateral (select agc_ctf_private.network_os_case(30,r.secret)->'answers'->>2 ans)x where member_id=me)
   ||chr(10)||flag);
 end if;
 $review$||needle);
end $help$;
