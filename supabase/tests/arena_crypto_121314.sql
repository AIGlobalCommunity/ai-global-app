begin;
do $quality$
declare p jsonb; l text; x text[]; a text; b text; actual text[]; picked text[]; candidates int; v text; final text; note text; recv text[]; rev text; decisions text[]:='{}';
 edge int; label text; ordered text[]; outcomes13 text[]:='{}'; route text; cnt int; cap int; pct int; raw text; lag int; maxlag int; states text[]:='{}';
begin
 for i in 1..96 loop
  p:=agc_ctf_private.crypto_cr012('cr012-quality:'||i);actual:='{}';picked:='{}';
  rev:=substring(p#>>'{files,01-cr012-reguly.txt}' from 'Rewizja bieżąca: ([0-9]+)');
  for l in select row_data from string_to_table(p#>>'{files,02-cr012-wersje.csv}',chr(10)) with ordinality q(row_data,n) where n>1 loop
   x:=string_to_array(l,';');a:=lower(trim(x[3]));b:=lower(trim(x[4]));
   if x[1]='F2' then
    select string_agg(trim(z),',' order by trim(z) collate "C") into a from unnest(string_to_array(a,',')) z;
    select string_agg(trim(z),',' order by trim(z) collate "C") into b from unnest(string_to_array(b,',')) z;
   elsif x[1]='F5' then a:=a::int::text;b:=b::int::text;end if;
   if a=b then continue;end if;
   actual:=array_append(actual,x[1]);
   select count(*),min(split_part(row_data,';',2)) into candidates,v from string_to_table(p#>>'{files,03-cr012-zrodla.csv}',chr(10)) row_data
    where split_part(row_data,';',1)=x[1] and split_part(row_data,';',3)=rev and split_part(row_data,';',4)='PROD' and split_part(row_data,';',5)='OK';
   if candidates<>1 then raise exception 'CR012 ambiguous proof';end if;
   picked:=array_append(picked,x[1]||'='||v);
  end loop;
  if cardinality(actual)<>4 or array_to_string(actual,'+') is distinct from p->'answers'->>0 or array_to_string(picked,',') is distinct from p->'answers'->>1 then raise exception 'CR012 incorrect reconciliation';end if;
  if not exists(select from unnest(picked) q(item) where q.item like '%=A') or not exists(select from unnest(picked) q(item) where q.item like '%=B') then raise exception 'CR012 expected mixed selection';end if;
  note:=p#>>'{files,04-cr012-odbior.txt}';recv:=regexp_match(note,'Odcisk oczekiwany: ([A-Z0-9-]+). Odcisk zmierzony: ([A-Z0-9-]+). Niezależny świadek: (OK|BRAK).');
  if recv is null then raise exception 'CR012 unreadable acceptance';end if;
  final:=case when recv[1]<>recv[2] then 'KWARANTANNA|ODCISK' when recv[3]<>'OK' then 'KWARANTANNA|SWIADEK' else 'SCAL|'||recv[1] end;
  if final is distinct from p->'answers'->>2 then raise exception 'CR012 incorrect resolution';end if;
  if final like 'SCAL|%' then final:='SCAL';end if;
  if final<>all(decisions) then decisions:=array_append(decisions,final);end if;

  p:=agc_ctf_private.crypto_cr013('triage-check-'||i);
  edge:=substring(p#>>'{files,01-triage-mandat.txt}' from '[[]([0-9]+),')::int;
  select string_agg(f[1]||'='||case when f[2]='LAB' then 'OBSERWUJ' when f[2]='PROD' and f[3]='MIGRACJA' and f[4]='ARCH-1' and f[5]::int>=edge and f[5]::int<edge+4 then 'WYCISZ' else 'ESKALUJ' end,',' order by f[1] collate "C")
   into label from (select string_to_array(line,';') f from regexp_split_to_table(p#>>'{files,02-triage.csv}',chr(10)) line where split_part(line,';',1)<>'ID') q;
  select array_agg(f[1] order by f[3]::int desc,f[4]::int) into ordered from (select string_to_array(line,';') f from regexp_split_to_table(p#>>'{files,03-triage-wlasciciele.csv}',chr(10)) line where split_part(line,';',1)<>'ID') q;
  note:=p#>>'{files,04-triage-decyzja.txt}';final:='PRZEKAZ|'||ordered[case when strpos(note,'można go zdjąć')>0 then 2 else 1 end];
  if label is distinct from p->'answers'->>0 or array_to_string(ordered,'>') is distinct from p->'answers'->>1 or final is distinct from p->'answers'->>2 then raise exception 'CR013 inconsistent triage';end if;
  v:=split_part(note,': ',2);if v<>all(outcomes13) then outcomes13:=array_append(outcomes13,v);end if;

  p:=agc_ctf_private.crypto_cr014('canary-check-'||i);
  select count(*),min(split_part(z,';',1)) into cnt,route from regexp_split_to_table(p#>>'{files,02-odbior-repliki.csv}',chr(10)) z where split_part(z,';',2)<>'WSCHOD' and split_part(z,';',3)='PROD' and split_part(z,';',4)='OK' and split_part(z,';',5)='OK';
  if cnt<>1 or route is distinct from p->'answers'->>0 then raise exception 'CR014 ambiguous replica';end if;
  raw:=p#>>'{files,03-odbior-ruch.csv}';cap:=substring(raw from 'POJEMNOSC;([0-9]+)')::int;
  with cohorts as(select split_part(z,';',2)::int n,split_part(z,';',3)::int lo from regexp_split_to_table(raw,chr(10)) z where split_part(z,';',1) in ('DOSTEP','PODPIS','KONTROLA')),
  feasible as(select j from generate_series(0,100) j cross join cohorts group by j having count(*)=3 and bool_and(j*n/100>=lo) and sum(j*n/100)<=cap)
  select min(j) into pct from feasible;
  if route||'|'||pct is distinct from p->'answers'->>1 then raise exception 'CR014 invalid canary share';end if;
  note:=p#>>'{files,04-odbior-proba.txt}';lag:=substring(note from 'kolejka: ([0-9]+)')::int;maxlag:=substring(note from 'limit kolejki: ([0-9]+)')::int;
  final:=case when note like '%dziennika: BRAK%' then 'COFNIJ|DZIENNIK' when lag>maxlag then 'COFNIJ|KOLEJKA' else 'UTRZYMAJ|'||route end;
  if final is distinct from p->'answers'->>2 then raise exception 'CR014 invalid canary verdict';end if;
  if final like 'UTRZYMAJ%' then final:='UTRZYMAJ';end if;
  if final<>all(states) then states:=array_append(states,final);end if;
 end loop;
 if cardinality(decisions)<>3 or cardinality(outcomes13)<>2 or cardinality(states)<>3 then raise exception 'Missing seeded verdicts';end if;
end $quality$;
do $test$ declare u uuid:=gen_random_uuid();v uuid:=gen_random_uuid();w uuid:=gen_random_uuid(); eid uuid; team1 uuid; team2 uuid; invite uuid; pub uuid; ans jsonb; code text; ret jsonb; base jsonb; m int; a int; denied boolean; begin
 insert into auth.users(id,is_anonymous,email_confirmed_at) values(u,false,now()),(v,false,now()),(w,false,now());
 insert into agc_ctf_private.mode_pass(member_id,mode,expires_at) values(u,'single',now()+interval '1 month'),(v,'single',now()+interval '1 month'),(w,'single',now()+interval '1 month');
 perform set_config('request.jwt.claim.sub',u::text,true);insert into arena2035.organizer values(u);
 base:=jsonb_build_object('title','Test SQL','mode','TOURNAMENT','teams',2,'seats',2,'minutes',5,'missions',array[1012,1013,1014],'passport',true,'hints',true,'publicBoard',true,'ranking',true,'hintPenalty',2,'wrongPenalty',3);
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
 for m in 1012..1014 loop ret:=public.agc_arena_match('open',jsonb_build_object('id',eid,'mission',m));
 if ret->>'flag' is not null or ret ? 'answers' or (ret->'files') ? (array['03-cr012-zrodla.csv','03-triage-wlasciciele.csv','03-odbior-ruch.csv'])[case when m>1000 then m-1011 else m-14 end] or (ret->'files') ? (array['04-cr012-odbior.txt','04-triage-decyzja.txt','04-odbior-proba.txt'])[case when m>1000 then m-1011 else m-14 end] then raise exception 'early disclosure';end if;
 select arena2035.case_data(m,secret)->'answers' into ans from arena2035.instance where team=team1 and mission=m;
 if public.agc_arena_match('hint',jsonb_build_object('id',eid,'mission',m,'stage',1,'request',gen_random_uuid()))->>'hint' is null then raise exception 'empty hint';end if;

 ret:=public.agc_arena_match('answer',jsonb_build_object('id',eid,'mission',m,'stage',1,'answer','INVALID','request',gen_random_uuid()));
 if ret->>'accepted' is distinct from 'false' then raise exception 'wrong answer accepted';end if;
 for a in 1..2 loop
   ret:=public.agc_arena_match('answer',jsonb_build_object('id',eid,'mission',m,'stage',a,'answer',ans->>(a-1),'request',gen_random_uuid()));
   if ret->>'accepted' is distinct from 'true' then raise exception 'analysis rejected';end if;
   ret:=public.agc_arena_match('open',jsonb_build_object('id',eid,'mission',m));
   if not ((ret->'files') ? (array['03-cr012-zrodla.csv','03-triage-wlasciciele.csv','03-odbior-ruch.csv'])[case when m>1000 then m-1011 else m-14 end]) or ((ret->'files') ? (array['04-cr012-odbior.txt','04-triage-decyzja.txt','04-odbior-proba.txt'])[case when m>1000 then m-1011 else m-14 end]) is distinct from (a=2) then raise exception 'wrong stage evidence in Multi';end if;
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

 for m in 15..17 loop
 ret:=public.genesis_crypto_stage(m); if ret ? 'answers' or ret->>'review' is not null or (ret->'files') ? (array['03-cr012-zrodla.csv','03-triage-wlasciciele.csv','03-odbior-ruch.csv'])[case when m>1000 then m-1011 else m-14 end] or (ret->'files') ? (array['04-cr012-odbior.txt','04-triage-decyzja.txt','04-odbior-proba.txt'])[case when m>1000 then m-1011 else m-14 end] then raise exception 'early disclosure';end if;
 select agc_ctf_private.crypto_manifest(m-3,seed::text||v::text)->'answers' into ans from agc_ctf_private.integrity_variant_key;
 for a in 0..2 loop ret:=public.genesis_crypto_stage(m,a,ans->>a);if ret->>'accepted'<>'true' then raise exception 'solo rejected';end if; if not ((ret->'files') ? (array['03-cr012-zrodla.csv','03-triage-wlasciciele.csv','03-odbior-ruch.csv'])[case when m>1000 then m-1011 else m-14 end]) or ((ret->'files') ? (array['04-cr012-odbior.txt','04-triage-decyzja.txt','04-odbior-proba.txt'])[case when m>1000 then m-1011 else m-14 end]) is distinct from (a>=1) then raise exception 'wrong stage evidence in Single';end if;end loop;
 if ret->>'completed'<>'true' then raise exception 'solo incomplete';end if;
 end loop;
end $test$;
rollback;
