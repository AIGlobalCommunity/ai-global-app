begin;
do $quality$
declare seed text; p jsonb; l text; q text; a text[]; b text[]; probes text[]; group_ids int[]; correct_first text; correct_second text; plan boolean; count_first int; count_second int; first_out text; second_out text; clue text[]; actual_index int;
 chip_ids text; review_code text; verdicts text; test_result text; archived text; path text[]; hole text[]; recovered text; npaths int; matching int; statuses text[];
 types9 text[]:='{}';types10 text[]:='{}';types11 text[]:='{}';first9 text[]:='{}';
begin
 for i in 1..96 loop
  seed:='batch-independent:'||i;
  p:=agc_ctf_private.crypto_manifest(9,seed);probes:=string_to_array(p#>>'{files,02-budzet-proby.csv}',chr(10));probes:=probes[2:cardinality(probes)];count_first:=0;correct_first:=null;
  foreach l in array probes loop
   a:=string_to_array(l,';');plan:=true;
   foreach first_out in array array['TAK','NIE'] loop
    select coalesce(array_agg(x),'{}') into group_ids from generate_series(4,7)x where a[x]=first_out;
    if cardinality(group_ids)>1 then
     count_second:=0;
     foreach q in array probes loop
      b:=string_to_array(q,';');
      if a[1]<>b[1] and a[3]::int+b[3]::int<=3 and (select count(distinct b[x]) from unnest(group_ids)x)=cardinality(group_ids) then count_second:=count_second+1;end if;
     end loop;
     if count_second=0 then plan:=false;end if;
    end if;
   end loop;
   if plan then count_first:=count_first+1;correct_first:=a[1];end if;
  end loop;
  if count_first<>1 or correct_first is distinct from p->'answers'->>0 then raise exception 'budget opener not unique';end if;
  clue:=regexp_match(p#>>'{files,03-budzet-telemetria.txt}','próba (P[0-9]): (TAK|NIE)');
  if clue[1] is distinct from correct_first then raise exception 'bad telemetry';end if;
  first_out:=clue[2];select string_to_array(x,';') into a from unnest(probes)x where split_part(x,';',1)=correct_first;
  select array_agg(x) into group_ids from generate_series(4,7)x where a[x]=first_out;
  count_second:=0;correct_second:=null;
  foreach q in array probes loop
   b:=string_to_array(q,';');
   if a[1]<>b[1] and a[3]::int+b[3]::int<=3 and (select count(distinct b[x]) from unnest(group_ids)x)=cardinality(group_ids) then count_second:=count_second+1;correct_second:=b[1];end if;
  end loop;
  if count_second<>1 or correct_second is distinct from p->'answers'->>1 then raise exception 'budget follow-up not unique';end if;
  clue:=regexp_match(p#>>'{files,04-budzet-decyzja.txt}','wynik (P[0-9]): (TAK|NIE)');
  if clue[1] is distinct from correct_second then raise exception 'wrong probe in final';end if;
  second_out:=clue[2];select string_to_array(x,';') into b from unnest(probes)x where split_part(x,';',1)=correct_second;
  select x-3 into strict actual_index from unnest(group_ids)x where b[x]=second_out;
  test_result:='H'||actual_index||'|'||(array['UZGODNIJ','ZAMROZ','WYCOFAJ','PRZEKAZ'])[actual_index];
  if test_result is distinct from p->'answers'->>2 then raise exception 'budget verdict';end if;
  if test_result<>all(types9) then types9:=types9||test_result;end if;
  if correct_first<>all(first9) then first9:=first9||correct_first;end if;

  p:=agc_ctf_private.crypto_manifest(10,seed);
  select string_agg(split_part(x,';',1),'+' order by split_part(x,';',1) collate "C"),
   max(split_part(x,';',1)) filter(where split_part(x,';',2)='Dwa różne źródła')
  into chip_ids,review_code from unnest(string_to_array(p#>>'{files,01-plan-powtorki.csv}',chr(10))) x
  where split_part(x,';',2) in ('Pełny łańcuch certyfikacji','Produkcyjny zakres wpisu','Dwa różne źródła');
  if chip_ids is distinct from p->'answers'->>0 then raise exception 'misclassified policy controls';end if;
  with readings as (
   select string_to_array(x,';') r from unnest(string_to_array(p#>>'{files,02-slepa-proba.csv}',chr(10)))x where split_part(x,';',1)<>'ID'
  )
  select string_agg(r[1]||'='||case when r[2]='LAB' or r[3]='PRZERWANY' or r[4]='AUDYT+AUDYT' then 'HOLD' when r[4] like '%?%' then 'UNKNOWN' else 'PASS' end,',' order by r[1] collate "C")
  into verdicts from readings;
  if verdicts is distinct from p->'answers'->>1 then raise exception 'misclassified blind samples';end if;
  q:=substring(p#>>'{files,03-odsloniecie.txt}' from 'nowe potwierdzenie źródeł: AUDYT[+]([A-Z?]+)');
  test_result:=(case q when 'ARCHIWUM' then 'PASS' when 'AUDYT' then 'HOLD' when '?' then 'UNKNOWN' end)||'|'||review_code;
  if test_result is distinct from p->'answers'->>2 then raise exception 'unexpected retest';end if;
  q:=split_part(test_result,'|',1);if q<>all(types10) then types10:=types10||q;end if;

  p:=agc_ctf_private.crypto_manifest(11,seed);
  with recursive pieces as (
   select string_to_array(x,';') r from unnest(string_to_array(p#>>'{files,02-certyfikat-puzzle.csv}',chr(10)))x where split_part(x,';',1)<>'ID'
  ), chain as (
   select array[r[1]] steps,r[3] edge from pieces where r[2]='START'
   union all select steps||r[1],r[3] from chain join pieces on r[2]=edge and r[1]<>all(steps) where cardinality(steps)<5
  )
  select count(*),min(array_to_string(steps,'>')) into npaths,l from chain where edge='KONIEC' and cardinality(steps)=5;
  if npaths<>1 or l is distinct from p->'answers'->>0 then raise exception 'jigsaw path not unique';end if;
  path:=string_to_array(l,'>');select string_to_array(x,';') into strict hole from unnest(string_to_array(p#>>'{files,02-certyfikat-puzzle.csv}',chr(10)))x where split_part(x,';',1)=any(path) and split_part(x,';',4)='BRAK';
  archived:=substring(p#>>'{files,01-certyfikat-reguly.txt}' from 'ARC-[0-9A-F]+');
  select count(*),min(split_part(x,';',4)) into matching,recovered from unnest(string_to_array(p#>>'{files,03-certyfikat-indeks.csv}',chr(10)))x
  where split_part(x,';',1)=archived and split_part(x,';',2)=hole[2] and split_part(x,';',3)=hole[3];
  if matching<>1 or hole[1]||'|'||recovered is distinct from p->'answers'->>1 then raise exception 'invalid archive index';end if;
  q:=case when (p#>>'{files,04-certyfikat-odbior.txt}') like '%: POTWIERDZONO.%' then 'ARCHIWIZUJ' else 'WSTRZYMAJ' end;
  if q||'|'||recovered is distinct from p->'answers'->>2 then raise exception 'invalid archive disposition';end if;
  if q<>all(types11) then types11:=types11||q;end if;
 end loop;
 if cardinality(types9)<>4 or cardinality(first9)<>5 or cardinality(types10)<>3 or cardinality(types11)<>2 then raise exception 'weak variant coverage';end if;
end $quality$;
do $test$ declare u uuid:=gen_random_uuid();v uuid:=gen_random_uuid();w uuid:=gen_random_uuid(); eid uuid; team1 uuid; team2 uuid; invite uuid; pub uuid; ans jsonb; code text; ret jsonb; base jsonb; m int; a int; denied boolean; begin
 insert into auth.users(id,is_anonymous,email_confirmed_at) values(u,false,now()),(v,false,now()),(w,false,now());
 insert into agc_ctf_private.mode_pass(member_id,mode,expires_at) values(u,'single',now()+interval '1 month'),(v,'single',now()+interval '1 month'),(w,'single',now()+interval '1 month');
 perform set_config('request.jwt.claim.sub',u::text,true);insert into arena2035.organizer values(u);
 base:=jsonb_build_object('title','Test SQL','mode','TOURNAMENT','teams',2,'seats',2,'minutes',5,'missions',array[1009,1010,1011],'passport',true,'hints',true,'publicBoard',true,'ranking',true,'hintPenalty',2,'wrongPenalty',3);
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
 for m in 1009..1011 loop ret:=public.agc_arena_match('open',jsonb_build_object('id',eid,'mission',m));
 if ret->>'flag' is not null or ret ? 'answers' or (ret->'files') ? (array['03-budzet-telemetria.txt','02-slepa-proba.csv','03-certyfikat-indeks.csv'])[case when m>1000 then m-1008 else m-11 end] or (ret->'files') ? (array['04-budzet-decyzja.txt','03-odsloniecie.txt','04-certyfikat-odbior.txt'])[case when m>1000 then m-1008 else m-11 end] then raise exception 'early disclosure';end if;
 select arena2035.case_data(m,secret)->'answers' into ans from arena2035.instance where team=team1 and mission=m;
 if public.agc_arena_match('hint',jsonb_build_object('id',eid,'mission',m,'stage',1,'request',gen_random_uuid()))->>'hint' is null then raise exception 'empty hint';end if;

 ret:=public.agc_arena_match('answer',jsonb_build_object('id',eid,'mission',m,'stage',1,'answer','INVALID','request',gen_random_uuid()));
 if ret->>'accepted' is distinct from 'false' then raise exception 'wrong answer accepted';end if;
 for a in 1..2 loop
   ret:=public.agc_arena_match('answer',jsonb_build_object('id',eid,'mission',m,'stage',a,'answer',ans->>(a-1),'request',gen_random_uuid()));
   if ret->>'accepted' is distinct from 'true' then raise exception 'analysis rejected';end if;
   ret:=public.agc_arena_match('open',jsonb_build_object('id',eid,'mission',m));
   if not ((ret->'files') ? (array['03-budzet-telemetria.txt','02-slepa-proba.csv','03-certyfikat-indeks.csv'])[case when m>1000 then m-1008 else m-11 end]) or ((ret->'files') ? (array['04-budzet-decyzja.txt','03-odsloniecie.txt','04-certyfikat-odbior.txt'])[case when m>1000 then m-1008 else m-11 end]) is distinct from (a=2) then raise exception 'wrong stage evidence in Multi';end if;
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
 if (select count(*) from arena2035.log where event=eid and kind='score')<>9 then raise exception 'score duplication';end if;
 if (select count(*) from arena2035.log where event=eid and kind='wrong')<>3 then raise exception 'penalty changed';end if;

 for m in 12..14 loop
 ret:=public.genesis_crypto_stage(m); if ret ? 'answers' or ret->>'review' is not null or (ret->'files') ? (array['03-budzet-telemetria.txt','02-slepa-proba.csv','03-certyfikat-indeks.csv'])[case when m>1000 then m-1008 else m-11 end] or (ret->'files') ? (array['04-budzet-decyzja.txt','03-odsloniecie.txt','04-certyfikat-odbior.txt'])[case when m>1000 then m-1008 else m-11 end] then raise exception 'early disclosure';end if;
 select agc_ctf_private.crypto_manifest(m-3,seed::text||v::text)->'answers' into ans from agc_ctf_private.integrity_variant_key;
 for a in 0..2 loop ret:=public.genesis_crypto_stage(m,a,ans->>a);if ret->>'accepted'<>'true' then raise exception 'solo rejected';end if; if not ((ret->'files') ? (array['03-budzet-telemetria.txt','02-slepa-proba.csv','03-certyfikat-indeks.csv'])[case when m>1000 then m-1008 else m-11 end]) or ((ret->'files') ? (array['04-budzet-decyzja.txt','03-odsloniecie.txt','04-certyfikat-odbior.txt'])[case when m>1000 then m-1008 else m-11 end]) is distinct from (a>=1) then raise exception 'wrong stage evidence in Single';end if;end loop;
 if ret->>'completed'<>'true' then raise exception 'solo incomplete';end if;
 end loop;
end $test$;
rollback;
