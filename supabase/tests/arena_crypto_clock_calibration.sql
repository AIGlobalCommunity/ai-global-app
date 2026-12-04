begin;
-- Independently reconstruct the timeline from the supplied files for many seeds.
do $solver$
declare pack jsonb; rows text[]; first_row text[]; second_row text[]; line text; p text[]; release_id text; utc0 int; utc1 int; start_window int; end_window int;
 x int; y int; signature_time int; receipt_time int; checkpoint_time int; raw_clock int; nr int; cap int; id_sign text; id_recv text; id_chk text; decision text; all_paths text[]:='{}';
begin
 for i in 1..96 loop
  pack:=agc_ctf_private.crypto_manifest(5,'clock-test:'||i);
  rows:=string_to_array(pack#>>'{files,02-impulsy-kalibracji.csv}',chr(10)); first_row:=string_to_array(rows[2],',');second_row:=string_to_array(rows[3],',');
  utc0:=first_row[1]::int;utc1:=second_row[1]::int;
  p:=regexp_match(pack#>>'{files,01-polityka.txt}', 'wyłącznie (REL-[A-F0-9]+).*\[([0-9]+),([0-9]+)\)');
  if p is null then raise exception 'unreadable policy';end if;
  release_id:=p[1];start_window:=p[2]::int;end_window:=p[3]::int;
  id_sign:=null;id_recv:=null;id_chk:=null;
  foreach line in array string_to_array(pack#>>'{files,03-zdarzenia.txt}',chr(10)) loop
   p:=string_to_array(line,' ');
   if p[2] is distinct from release_id or p[3] is distinct from 'PROD' then continue;end if;
   raw_clock:=p[6]::int;
   if p[5] in ('PODPIS','ODBIOR') then
    x:=case when p[4]='A' then 2 else 3 end;
    y:=utc0+(utc1-utc0)*(raw_clock-first_row[x]::int)/(second_row[x]::int-first_row[x]::int);
    if p[5]='PODPIS' then id_sign:=p[1];signature_time:=y;else id_recv:=p[1];receipt_time:=y;end if;
   end if;
  end loop;
  if id_sign is null or id_recv is null then raise exception 'missing signature or receipt';end if;
  foreach line in array string_to_array(pack#>>'{files,03-zdarzenia.txt}',chr(10)) loop
   p:=string_to_array(line,' ');
   if p[2]=release_id and p[3]='PROD' and p[5]='CHECKPOINT' and p[6]::int>receipt_time then
    if id_chk is not null then raise exception 'ambiguous checkpoint';end if;
    id_chk:=p[1];checkpoint_time:=p[6]::int;
   end if;
  end loop;
  p:=regexp_match(pack#>>'{files,04-rejestr.txt}', 'Odbiór (Z[0-9]+) ma numer ([0-9]+). Checkpoint (Z[0-9]+) pokrywa numery do ([0-9]+)');
  if p is null or p[1] is distinct from id_recv or p[3] is distinct from id_chk then raise exception 'invalid archive reference';end if;
  nr:=p[2]::int;cap:=p[4]::int;
  decision:=case when signature_time<start_window or signature_time>=end_window then 'WSTRZYMAJ|OKNO' when nr>cap then 'WSTRZYMAJ|ARCHIWUM' else 'DOPUSC|OK' end;
  if pack->'answers' is distinct from to_jsonb(array[signature_time||'|'||receipt_time,id_sign||'|'||id_recv||'|'||id_chk,decision]) then raise exception 'evidence does not support grading';end if;
  if decision<>all(all_paths) then all_paths:=all_paths||decision;end if;
 end loop;
 if cardinality(all_paths)<>3 then raise exception 'incomplete verdict coverage';end if;
end $solver$;
do $test$ declare u uuid:=gen_random_uuid();v uuid:=gen_random_uuid();w uuid:=gen_random_uuid(); eid uuid; team1 uuid; team2 uuid; invite uuid; pub uuid; ans jsonb; code text; ret jsonb; base jsonb; m int; a int; denied boolean; begin
 insert into auth.users(id,is_anonymous,email_confirmed_at) values(u,false,now()),(v,false,now()),(w,false,now());
 insert into agc_ctf_private.mode_pass(member_id,mode,expires_at) values(u,'single',now()+interval '1 month'),(v,'single',now()+interval '1 month'),(w,'single',now()+interval '1 month');
 perform set_config('request.jwt.claim.sub',u::text,true);insert into arena2035.organizer values(u);
 base:=jsonb_build_object('title','Test SQL','mode','TOURNAMENT','teams',2,'seats',2,'minutes',5,'missions',array[1005],'passport',true,'hints',true,'publicBoard',true,'ranking',true,'hintPenalty',2,'wrongPenalty',3);
 eid:=(public.agc_arena_match('create',jsonb_build_object('config',base))->>'id')::uuid;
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
 for m in 1005..1005 loop ret:=public.agc_arena_match('open',jsonb_build_object('id',eid,'mission',m));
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

 for m in 8..8 loop
 ret:=public.genesis_crypto_stage(m); if ret ? 'answers' or ret->>'review' is not null then raise exception 'early disclosure';end if;
 select agc_ctf_private.crypto_manifest(m-3,seed::text||v::text)->'answers' into ans from agc_ctf_private.integrity_variant_key;
 for a in 0..2 loop ret:=public.genesis_crypto_stage(m,a,ans->>a);if ret->>'accepted'<>'true' then raise exception 'solo rejected';end if;end loop;
 if ret->>'completed'<>'true' then raise exception 'solo incomplete';end if;
 end loop;
end $test$;
rollback;
