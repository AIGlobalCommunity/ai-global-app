begin;
-- Validate publication-safe evidence, unique optima and both cap outcomes independently of the grading search.
do $solver$
declare pack jsonb; lines text[]; l text; p text[]; num int; primary_set text[]; alt_set text[]; withdrawn text; starting text; changed text; required_cost int; lim int;
        expected text; max_caps int:=0; short_caps int:=0; lost_monitor int:=0; lost_audit int:=0;
begin
 for i in 1..96 loop
  pack:=agc_ctf_private.crypto_manifest(6,'min-audit:'||i);
  lines:=string_to_array(pack#>>'{files,02-karty-pakietu.csv}',chr(10));primary_set:='{}';alt_set:='{}';required_cost:=0;
  p:=regexp_match(pack#>>'{files,03-zmiana.txt}','do (E[0-9]+).*limitem ([0-9]+)');
  if p is null then raise exception 'missing withdrawal or cap';end if;
  withdrawn:=p[1];lim:=p[2]::int;
  for num in 2..cardinality(lines) loop
   p:=string_to_array(lines[num],';');
   if p[2] in('MONITOR','AUDYT') then
    primary_set:=array_append(primary_set,p[1]);
    if p[1]=withdrawn then
     if p[2]='MONITOR' then lost_monitor:=lost_monitor+1;else lost_audit:=lost_audit+1;end if;
    end if;
   elsif p[2] in('KONTROLA','DEPOT') then
    alt_set:=array_append(alt_set,p[1]);required_cost:=required_cost+p[4]::int;
   end if;
  end loop;
  select string_agg(x,'+' order by x collate "C") into starting from unnest(primary_set)x;
  select string_agg(x,'+' order by x collate "C") into changed from unnest(alt_set)x;
  if lim>=required_cost then expected:='PRZEKAZ|'||required_cost;max_caps:=max_caps+1;
  else expected:='WSTRZYMAJ|'||(required_cost-lim);short_caps:=short_caps+1;end if;
  if not withdrawn=any(primary_set) or withdrawn=any(alt_set) or pack->'answers' is distinct from to_jsonb(array[starting,changed,expected]) then
   raise exception 'incorrect minimum evidence set';
  end if;
 end loop;
 if least(max_caps,short_caps,lost_monitor,lost_audit)=0 then raise exception 'fixture lacks coverage';end if;
end $solver$;
do $test$ declare u uuid:=gen_random_uuid();v uuid:=gen_random_uuid();w uuid:=gen_random_uuid(); eid uuid; team1 uuid; team2 uuid; invite uuid; pub uuid; ans jsonb; code text; ret jsonb; base jsonb; m int; a int; denied boolean; begin
 insert into auth.users(id,is_anonymous,email_confirmed_at) values(u,false,now()),(v,false,now()),(w,false,now());
 insert into agc_ctf_private.mode_pass(member_id,mode,expires_at) values(u,'single',now()+interval '1 month'),(v,'single',now()+interval '1 month'),(w,'single',now()+interval '1 month');
 perform set_config('request.jwt.claim.sub',u::text,true);insert into arena2035.organizer values(u);
 base:=jsonb_build_object('title','Test SQL','mode','TOURNAMENT','teams',2,'seats',2,'minutes',5,'missions',array[1006],'passport',true,'hints',true,'publicBoard',true,'ranking',true,'hintPenalty',2,'wrongPenalty',3);
 eid:=(public.agc_arena_match('create',jsonb_build_object('config',base))->>'id')::uuid;
 update arena2035.event set cr006_edition=1 where id=eid;
 select join_code,spectator into invite,pub from arena2035.event where id=eid;
 if (select config->>'missionMode' from arena2035.event where id=eid) is distinct from 'independent' then raise exception 'Jeopardy default';end if;
 perform set_config('request.jwt.claim.sub',v::text,true);
 perform public.agc_arena_match('join',jsonb_build_object('code',invite,'nick','Tester'));select team into team1 from arena2035.member where member=v;
 perform public.agc_arena_match('chat',jsonb_build_object('id',eid,'text','tajna rozmowa'));
 perform set_config('request.jwt.claim.sub',w::text,true);
 denied:=false;begin perform public.agc_arena_match('start',jsonb_build_object('id',eid));exception when others then denied:=true;end;if not denied then raise exception 'host access';end if;
 perform public.agc_arena_match('join',jsonb_build_object('code',invite,'team',team1,'nick','Reviewer'));
 if not exists(select from arena2035.member where event=eid and team=team1 and member=w) then raise exception 'reviewer not assigned';end if;
 perform set_config('request.jwt.claim.sub',u::text,true);perform public.agc_arena_match('start',jsonb_build_object('id',eid));
 perform public.agc_arena_match('pause',jsonb_build_object('id',eid));perform public.agc_arena_match('resume',jsonb_build_object('id',eid));
 perform set_config('request.jwt.claim.sub',v::text,true);
 for m in 1006..1006 loop ret:=public.agc_arena_match('open',jsonb_build_object('id',eid,'mission',m));
 if ret->>'flag' is not null or ret ? 'answers' then raise exception 'early disclosure';end if;
 select arena2035.case_data(m,secret)->'answers' into ans from arena2035.instance where team=team1 and mission=m;
 if public.agc_arena_match('hint',jsonb_build_object('id',eid,'mission',m,'stage',1,'request',gen_random_uuid()))->>'hint' is null then raise exception 'empty hint';end if;

 ret:=public.agc_arena_match('answer',jsonb_build_object('id',eid,'mission',m,'stage',1,'answer','INVALID','request',gen_random_uuid()));
 if ret->>'accepted' is distinct from 'false' then raise exception 'wrong answer accepted';end if;
 for a in 1..2 loop
   ret:=public.agc_arena_match('answer',jsonb_build_object('id',eid,'mission',m,'stage',a,'answer',ans->>(a-1),'request',gen_random_uuid()));
   if ret->>'accepted' is distinct from 'true' then raise exception 'analysis rejected';end if;
 end loop;
 ret:=public.agc_arena_match('open',jsonb_build_object('id',eid,'mission',m));
 if ret->>'reviewWait' is distinct from 'true' or ret->>'flag' is not null then raise exception 'analyst view failed';end if;
 ret:=public.agc_arena_match('answer',jsonb_build_object('id',eid,'mission',m,'stage',3,'answer',ans->>2,'request',gen_random_uuid()));
 if ret->>'reviewWait' is distinct from 'true' or ret->>'accepted' is distinct from 'false' then raise exception 'analyst approved own work';end if;
 perform set_config('request.jwt.claim.sub',w::text,true);
 ret:=public.agc_arena_match('open',jsonb_build_object('id',eid,'mission',m));
 if ret->>'next' is distinct from '3' or ret->>'reviewWait' is distinct from 'false' then raise exception 'reviewer handoff failed';end if;
 ret:=public.agc_arena_match('answer',jsonb_build_object('id',eid,'mission',m,'stage',3,'answer',ans->>2,'request',gen_random_uuid()));
 if ret->>'accepted' is distinct from 'true' or ret->>'flag' is null then raise exception 'reviewer rejected';end if;
 code:=ret->>'flag';for a in 1..2 loop perform public.agc_arena_match('flag',jsonb_build_object('id',eid,'mission',m,'answer',code,'request',gen_random_uuid()));end loop; perform set_config('request.jwt.claim.sub',v::text,true);
 end loop;
 if (select count(*) from arena2035.log where event=eid and kind='score')<>3 then raise exception 'score duplication';end if;
 if (select count(*) from arena2035.log where event=eid and kind='wrong')<>1 then raise exception 'penalty changed';end if;

 insert into agc_ctf_private.bin_progress(member,mission,cr006_edition) values(v,9,1);
 for m in 9..9 loop
 ret:=public.genesis_crypto_stage(m); if ret ? 'answers' or ret->>'review' is not null then raise exception 'early disclosure';end if;
 select agc_ctf_private.crypto_manifest(m-3,seed::text||v::text)->'answers' into ans from agc_ctf_private.integrity_variant_key;
 for a in 0..2 loop ret:=public.genesis_crypto_stage(m,a,ans->>a);if ret->>'accepted'<>'true' then raise exception 'solo rejected';end if;end loop;
 if ret->>'completed'<>'true' then raise exception 'solo incomplete';end if;
 ret:=public.genesis_crypto_stage(9,p_repeat=>true);
 if ret->>'edition' is distinct from '2' or ret->>'step' is distinct from '0' or ret->>'completed' is distinct from 'true' then raise exception 'legacy replay failed';end if;
 end loop;
end $test$;
rollback;
