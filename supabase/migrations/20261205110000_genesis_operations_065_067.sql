-- OP065–067: procurement, recovery scheduling and intrusion reporting.
create function agc_ctf_private.procurement_recovery_report_case(m integer, secret text) returns jsonb
language plpgsql immutable strict set search_path='' as $$
declare h bytea:=sha256(convert_to(secret||':operations65:'||m,'UTF8'));tag text:=upper(substr(encode(h,'hex'),1,8));
 i int;j int;k int;n int;v int;pick int:=1+get_byte(h,0)%4; cost int;bad int:=0;miss int:=0;limitv int;
 a text;b text;c text;id text;chosen text;state text;decision text;svc text;src text;
 ids text[]:='{}'; durations int[]:='{}'; times int[]:='{}'; seq text[]; ans text[];
 f jsonb;s jsonb;t jsonb;
begin
 if m=65 then
  -- A procurement tender: mandatory gates first, then total lifecycle cost.
  a:='offer,provenance,update_hours,continuity_hours,price,maintenance';limitv:=12+get_byte(h,1)%5;
  for i in 1..8 loop
   id:='OFF-'||tag||'-'||lpad(i::text,2,'0');j:=1+(i-1)%4;
   if j=pick then
    v:=40+get_byte(h,2)%15+case when i<=4 then 0 else 10 end;
    n:=8+get_byte(h,3)%5;
    a:=a||chr(10)||format('%s,VERIFIED,%s,3,%s,%s',id,limitv-1,v,n);
    if i<=4 then chosen:=id;cost:=v+3*n;end if;
   else
    a:=a||chr(10)||format('%s,%s,%s,%s,%s,4',id,case when j=1+pick%4 then 'UNKNOWN' else 'VERIFIED' end,case when j=1+(pick+1)%4 then limitv+1 else limitv end,case when j=1+(pick+2)%4 then 7 else 3 end,20+i);
   end if;
  end loop;
  f:=jsonb_build_object('/evidence/offers.csv',a,'/evidence/tender.txt',format('Fikcyjny przetarg GENESIS: provenance=VERIFIED, update_hours<=%s, continuity_hours<=4. Tylko oferty spełniające wszystkie warunki podlegają porównaniu. TCO=price+3*maintenance. Wybierz minimalne TCO. Raport ID_OFERTY|TCO.',limitv));
  -- Set-cover selection with a shared control and cheaper incomplete alternatives.
  n:=3+get_byte(h,4)%3;k:=2+get_byte(h,5)%3;cost:=n+k;
  b:='control,covers,cost,verified'||chr(10)||
   format('CTRL-%s-A,ORIGIN+UPDATE,%s,YES',tag,n)||chr(10)||format('CTRL-%s-B,RECOVERY,%s,YES',tag,k)||chr(10)||
   format('CTRL-%s-C,ORIGIN,%s,YES',tag,n)||chr(10)||format('CTRL-%s-D,UPDATE,%s,YES',tag,2)||chr(10)||
   format('CTRL-%s-E,UPDATE+RECOVERY,%s,YES',tag,n+k+1)||chr(10)||format('CTRL-%s-F,ORIGIN+UPDATE+RECOVERY,1,NO',tag);
  s:=jsonb_build_object('/evidence/controls.csv',b,'/evidence/contract.txt',format('Do umowy wybierz zweryfikowane kontrole pokrywające ORIGIN,UPDATE,RECOVERY. Koszt minimalny, limit %s. Pokrycie łączne, bez podwójnego liczenia. Raport posortowane ID kontroli|KOSZT. Porównaj co najmniej dwa dopuszczalne zestawy.',cost+4));
  c:='check,offer,result,receipt';bad:=get_byte(h,6)%3;miss:=get_byte(h,7)%2;
  for i in 1..8 loop c:=c||chr(10)||format('RC-%s-%s,%s,%s,%s',tag,i,case when i<=6 then chosen else 'OTHER' end,case when i<=bad or i=8 then 'FAIL' else 'PASS' end,case when (i=6 and miss=1) or i=7 then 'MISSING' else 'SIGNED' end);end loop;
  t:=jsonb_build_object('/evidence/receipts.csv',c,'/evidence/award.txt','Odbiór wybranej oferty wymaga wszystkich sześciu jej pokwitowań PASS i SIGNED. Odrzuć wiersze OTHER. Zlicz FAIL i MISSING osobno. Raport ID_OFERTY|FAIL|MISSING|AWARD albo HOLD.');
  -- Recover stage 1 TCO from the deterministic winning price and maintenance.
  ans:=array[chosen||'|'||(40+get_byte(h,2)%15+3*(8+get_byte(h,3)%5)),'CTRL-'||tag||'-A|CTRL-'||tag||'-B|'||cost,concat_ws('|',chosen,bad,miss,case when bad=0 and miss=0 then 'AWARD' else 'HOLD' end)];
 elsif m=66 then
  -- Business impact + constrained parallel recovery graph.
  a:='service,loss_per_hour,max_loss,rpo_minutes,required';limitv:=0;
  for i in 1..8 loop
   id:='SVC-'||tag||'-'||lpad(i::text,2,'0');v:=100+20*(get_byte(h,i)%8);
   n:=case when i=pick then 2 else 4+i end;
   a:=a||chr(10)||format('%s,%s,%s,%s,%s',id,v,v*n,5+get_byte(h,i+8)%16,case when i<=4 then 'YES' else 'NO' end);
   if i=pick then chosen:=id;limitv:=5+get_byte(h,i+8)%16;end if;
  end loop;
  f:=jsonb_build_object('/evidence/impact.csv',a,'/evidence/bia.txt','Oblicz graniczny czas przerwy (max_loss/loss_per_hour) w godzinach. Wybierz wymaganą usługę z najkrótszym czasem. RTO ćwiczenia równa się temu czasowi razy 60 min, RPO odczytaj z tabeli. Raport ID_USLUGI|RTO_MIN|RPO_MIN.');
  seq:=array(select 'JOB-'||tag||'-'||lpad((1+((x*5+pick)%7))::text,2,'0') from generate_series(1,7)x order by x);
  b:='job,after,minutes';durations:=array[10+get_byte(h,12)%11,15+get_byte(h,13)%11,20+get_byte(h,14)%11,12+get_byte(h,15)%9,15+get_byte(h,16)%11,8+get_byte(h,17)%8,5+get_byte(h,18)%6];
  for i in 1..7 loop
   src:=case i when 1 then 'START' when 2 then seq[1] when 3 then seq[1] when 4 then seq[2] when 5 then seq[3] when 6 then seq[4]||'+'||seq[5] else seq[6] end;
   b:=b||chr(10)||format('%s,%s,%s',seq[i],src,durations[i]);
  end loop;
  times:=array[durations[1],durations[1]+durations[2],durations[1]+durations[3],durations[1]+durations[2]+durations[4],durations[1]+durations[3]+durations[5]];
  n:=greatest(times[4],times[5])+durations[6]+durations[7];
  -- Break ties deterministically with lexicographic full path.
  src:=seq[1]||'>'||seq[2]||'>'||seq[4]||'>'||seq[6]||'>'||seq[7];
  svc:=seq[1]||'>'||seq[3]||'>'||seq[5]||'>'||seq[6]||'>'||seq[7];
  if times[5]>times[4] or (times[5]=times[4] and svc<src) then src:=svc;end if;
  s:=jsonb_build_object('/evidence/jobs.csv',b,'/evidence/schedule.txt','Zadania startują po zakończeniu wszystkich after (separator +); START oznacza brak zależności. Niezależne zadania mogą działać równolegle. Wyznacz najwcześniejsze zakończenie całej operacji i ścieżkę krytyczną. Remis: alfabetycznie pierwsza pełna ścieżka. Raport MINUTY|ID>ID>... .');
  c:='trial,service,restore_min,data_loss_min,signature';bad:=0;miss:=0;
  for i in 1..8 loop
   v:=90+get_byte(h,i+19)%40;k:=greatest(0,limitv-4+get_byte(h,i+10)%9);
   state:=case when i=5 and get_byte(h,5)%2=1 then 'PENDING' else 'SIGNED' end;
   if i<=6 and (v>120 or k>limitv or state<>'SIGNED') then bad:=bad+1;end if;
   c:=c||chr(10)||format('TR-%s-%s,%s,%s,%s,%s',tag,i,case when i<=6 then chosen else 'OTHER' end,v,k,state);
  end loop;
  t:=jsonb_build_object('/evidence/recovery.csv',c,'/evidence/validation.txt','Niezależna próba dla wybranej usługi: restore_min<=RTO i data_loss_min<=RPO i SIGNED. Zlicz niezgodne próby raz na wiersz; wszystkie 6 muszą spełnić wymagania. Raport ID_USLUGI|NIEZGODNE|READY albo REPLAN.');
  ans:=array[concat_ws('|',chosen,120,limitv),concat_ws('|',n,src),concat_ws('|',chosen,bad,case when bad=0 then 'READY' else 'REPLAN' end)];
 elsif m=67 then
  -- Synthetic reporting pipeline: canonical ordering, evidence provenance and corrected scope.
  a:='event,case_id,phase,minute,confidence,source';chosen:='INC-'||tag;seq:=array['INITIAL','ACCESS','COLLECT','CONTAIN'];
  for i in 1..16 loop
   j:=1+(i-1)%4;k:=1+(i-1)/4;id:='EV-'||tag||'-'||lpad(i::text,2,'0');
   v:=10*j+get_byte(h,j)%5;
   if k=pick then
    a:=a||chr(10)||format('%s,%s,%s,%s,VERIFIED,SRC-%s',id,chosen,seq[j],v,j);
    ids:=array_append(ids,id);
   else
    a:=a||chr(10)||format('%s,%s,%s,%s,%s,SRC-%s',id,case when k=1+pick%4 then 'OTHER' else chosen end,seq[j],v-2,case when k=1+pick%4 then 'VERIFIED' else 'UNVERIFIED' end,j);
   end if;
  end loop;
  f:=jsonb_build_object('/evidence/events.csv',a,'/evidence/reporting.txt',format('Meldunek dotyczy %s. Użyj wyłącznie VERIFIED tej sprawy. Uporządkuj według minute rosnąco; wymagane cztery fazy INITIAL,ACCESS,COLLECT,CONTAIN. Raport cztery ID zdarzeń w kolejności czasu oddzielone |.',chosen));
  b:='asset,case_id,classification,observed,confirmed,source';n:=0;v:=0;
  for i in 1..12 loop
   id:='ASSET-'||tag||'-'||lpad(i::text,2,'0');j:=1+(i+pick)%4;
   state:=case when j=1 or j=2 then 'YES' else 'NO' end;
   if i<=10 and state='YES' then n:=n+1; if j=1 then v:=v+1;end if;end if;
   b:=b||chr(10)||format('%s,%s,%s,YES,%s,LOG-%s',id,case when i<=10 then chosen else 'OTHER' end,case when j=1 then 'CRITICAL' else 'STANDARD' end,state,i);
  end loop;
  s:=jsonb_build_object('/evidence/scope.csv',b,'/evidence/impact-policy.txt','Raport zakresu: zlicz wyłącznie confirmed=YES dla właściwej sprawy; osobno wszystkie potwierdzone zasoby oraz potwierdzone CRITICAL. Poziom HIGH jeżeli >=2 CRITICAL, inaczej MEDIUM. Raport ID_SPRAWY|WSZYSTKIE|KRYTYCZNE|HIGH albo MEDIUM.');
  c:='correction,asset,signature,confirmed';bad:=0;miss:=0;
  -- Correct one verified critical asset and one unverified attempt; deduplication by unique asset.
  for i in 1..10 loop
   j:=1+(i+pick)%4;
   if j=1 and bad=0 then
    id:='ASSET-'||tag||'-'||lpad(i::text,2,'0');c:=c||chr(10)||format('COR-%s-1,%s,VALID,NO',tag,id);bad:=1;
   elsif j=2 and miss=0 then
    id:='ASSET-'||tag||'-'||lpad(i::text,2,'0');c:=c||chr(10)||format('COR-%s-2,%s,UNVERIFIED,NO',tag,id);miss:=1;
   end if;
  end loop;
  t:=jsonb_build_object('/evidence/corrections.csv',c,'/evidence/handover.txt','Tylko VALID aktualizuje confirmed. Ponownie oblicz zakres i priorytet tej samej sprawy; przekaż sprostowany meldunek. Raport ID_SPRAWY|WSZYSTKIE|KRYTYCZNE|HIGH albo MEDIUM.');
  ans:=array[array_to_string(ids,'|'),concat_ws('|',chosen,n,v,case when v>=2 then 'HIGH' else 'MEDIUM' end),concat_ws('|',chosen,n-bad,v-bad,case when v-bad>=2 then 'HIGH' else 'MEDIUM' end)];
 else raise exception 'Unsupported operations lab';end if;
 return jsonb_build_object('files',f,'stage2',s,'stage3',t,'answers',ans,'review','Zastosuj wymagania, przeanalizuj alternatywy, zweryfikuj dowody. Raporty: '||array_to_string(ans,' → '));
end $$;
revoke all on function agc_ctf_private.procurement_recovery_report_case(integer,text) from public,anon,authenticated;
do $migration$
declare patch record;target regprocedure;def text;
begin
 for patch in select * from(values
 ('console_case','if m between 62 and 64 then','if m between 65 and 67 then return agc_ctf_private.procurement_recovery_report_case(m,secret);end if; if m between 62 and 64 then'),
 ('shadow_case','m between 44 and 64','m between 44 and 67'),
 ('agc_ctf','between 13 and 64','between 13 and 67'),('agc_ctf','between 26 and 64','between 26 and 67'),
 ('agc_ctf_help','between 26 and 64','between 26 and 67'),
 ('agc_ctf_help','case p_mission when 62',$h$case p_mission when 65 then (array['Najpierw odrzuć oferty niespełniające bramek.','TCO obejmuje trzy lata utrzymania.','Sprawdź pokrycie wszystkich trzech ryzyk i koszt zestawu.','Uwzględnij tylko pokwitowania wybranej oferty.'])[lvl] when 66 then (array['Podziel dopuszczalną stratę przez koszt godziny.','Zadania niezależne mogą działać równolegle.','Dla zbieżnych zależności wybierz najpóźniejsze zakończenie.','Sprawdź RTO, RPO i podpis każdej próby.'])[lvl] when 67 then (array['Ogranicz zakres do właściwego ID sprawy.','Uporządkuj tylko potwierdzone zdarzenia.','Licz potwierdzone zasoby, osobno krytyczne.','Nie stosuj niezweryfikowanej korekty.'])[lvl] when 62$h$),
 ('agc_ctf_operation_stage','between 13 and 64','between 13 and 67'),('agc_ctf_operation_stage','62,63,64 then','62,63,64,65,66,67 then'),('agc_ctf_operation_stage','between 44 and 64','between 44 and 67'),
 ('agc_ctf_stage_catalog','between 2 and 64','between 2 and 67'),('agc_ctf_foundation_report','between 1 and 64','between 1 and 67'),('record_assessment_stage','between 1 and 64','between 1 and 67')
 )v(fn,old,new) loop
 select oid::regprocedure into strict target from pg_proc where pronamespace='agc_ctf_private'::regnamespace and proname=patch.fn;
 def:=pg_get_functiondef(target);if strpos(def,patch.old)=0 then raise exception 'Unexpected implementation %: %',target,patch.old;end if;execute replace(def,patch.old,patch.new);
 end loop;
end $migration$;
insert into agc_ctf_private.operation_catalog(mission,title,difficulty,ready) values (65,'Tender Fortress',8,true),(66,'Recovery Clock',9,true),(67,'Incident Chronicle',8,true);
insert into agc_ctf_private.nice_statement_220 values
 ('T2072','Evaluate offers to ensure conformance with C-SCRM requirements'),('K0838','Knowledge of supply chain risk management policies and procedures'),('S0812','Skill in performing supply chain analysis'),('T2071','Recommend cost-effective supply chain security controls or control enhancements'),
 ('T1126','Determine disaster recovery and continuity of operations system requirements'),('K1286','Knowledge of Business Impact Analysis (BIA)'),('S0575','Skill in developing network infrastructure contingency and recovery plans'),('T1150','Test disaster recovery and continuity of operations plans for systems prior to deployment'),
 ('T1804','Prepare network intrusion reports'),('S0505','Skill in performing intrusion data analysis'),('K0845','Knowledge of cyber intrusion activity phases'),('S0783','Skill in creating decision support materials') on conflict do nothing;
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values
 (65,1,'nice','T2072','tender-gates',1,10,8),(65,1,'nice','K0838','tender-policy',1,10,8),(65,2,'nice','T2071','control-coverage',1,10,8),(65,3,'nice','S0812','supplier-acceptance',1,10,8),(65,2,'ecsf','skills:Analyse and consolidate organisation''s quality and risk management practices','procurement-risk',1,10,8),
 (66,1,'nice','T1126','recovery-requirements',1,10,9),(66,1,'nice','K1286','business-impact',1,10,9),(66,2,'nice','S0575','parallel-recovery-plan',1,10,9),(66,3,'nice','T1150','recovery-validation',1,10,9),(66,3,'ecsf','knowledge:Risk management tools','recovery-risk',1,10,9),
 (67,1,'nice','K0845','incident-phases',1,10,8),(67,1,'nice','S0505','verified-timeline',1,10,8),(67,2,'nice','S0783','impact-brief',1,10,8),(67,3,'nice','T1804','corrected-intrusion-report',1,10,8),(67,3,'ecsf','skills:Conduct technical analysis and reporting','incident-handover',1,10,8);
