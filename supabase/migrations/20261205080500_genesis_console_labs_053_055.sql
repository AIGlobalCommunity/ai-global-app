-- OP053–055. Synthetic evidence only; staged server-side verification.
create function agc_ctf_private.console_case_trust(m integer, secret text) returns jsonb language plpgsql immutable strict set search_path='' as $$
declare h bytea:=sha256(convert_to(secret||':trust53:'||m,'UTF8')); tag text:=upper(substr(encode(h,'hex'),1,8)); d int:=get_byte(h,0)%4;
 i int;j int;k int;n int;v int; delta int; startv int; lenv int; offv int; countv int:=0; bad int:=0; suspect int; gap int; total int;
 a text;b text;c text;id text;actor text;sessionid text;payload text;digest text;prev text;actual text;stored text;decision text;goodid text;targetid text;
 ids text[]:='{}';ans text[];files jsonb;nextfiles jsonb;finalfiles jsonb; imagehex text:=''; entries jsonb:='[]';
begin
 if m=53 then
  -- Correlate three distinct sources by session, not by a coincidental user or timestamp.
  suspect:=1+get_byte(h,1)%12;
  a:='session,user,device,auth_time,result';b:='session,device,proxy_time,destination';c:='session,device,endpoint_time,action';
  for i in 1..12 loop
   id:='SES-'||tag||'-'||lpad(i::text,2,'0');actor:='U-'||lpad((1+i%4)::text,2,'0');startv:=100+i*11;
   a:=a||chr(10)||format('%s,%s,D-%s,%s,%s',id,actor,1+i%3,startv,case when i%5=0 and i<>suspect then 'DENIED' else 'OK' end);
   b:=b||chr(10)||format('%s,D-%s,%s,%s',id,1+i%3,startv+2,case when i=suspect or i%3=0 then 'RESTRICTED' else 'NORMAL' end);
   c:=c||chr(10)||format('%s,D-%s,%s,%s',id,1+i%3,startv+case when i=suspect then 4 else 20 end,case when i=suspect or i%4=0 then 'EXPORT' else 'READ' end);
   if i=suspect then sessionid:=id;gap:=4;end if;
  end loop;
  files:=jsonb_build_object('/evidence/auth.csv',a,'/evidence/proxy.csv',b,'/evidence/endpoint.csv',c,'/evidence/correlation.txt','Sekundy od początku okna, zegary zsynchronizowane. Szukaj jednej sesji: OK w auth, RESTRICTED w proxy, EXPORT w endpoint, identyczny device i session, kolejność auth < proxy < endpoint, odstęp endpoint-auth <= 8 s. Raport SESSION|ODSTEP_S.');
  a:='event,session,asset,bytes,outcome';total:=0;
  for i in 1..18 loop
   id:='EV-'||tag||'-'||lpad(i::text,2,'0');v:=100+get_byte(h,i)*4;
   if i in (2,7,13) then total:=total+v; a:=a||chr(10)||format('%s,%s,VAULT,%s,COMPLETE',id,sessionid,v);
   elsif i in (4,10) then a:=a||chr(10)||format('%s,%s,VAULT,%s,BLOCKED',id,sessionid,v);
   else a:=a||chr(10)||format('%s,OTHER-%s,VAULT,%s,COMPLETE',id,i,v);end if;
  end loop;
  nextfiles:=jsonb_build_object('/evidence/exports.csv',a,'/evidence/impact.txt','Dla potwierdzonej sesji policz tylko COMPLETE na VAULT, wyklucz BLOCKED i inne sesje. Raport SESSION|LICZBA|SUMA_BYTES.');
  b:='check,session,result';bad:=get_byte(h,2)%3;
  for i in 1..5 loop b:=b||chr(10)||format('CHK-%s-%s,%s,%s',tag,i,sessionid,case when i<=bad then 'FAIL' else 'PASS' end);end loop;
  finalfiles:=jsonb_build_object('/evidence/containment.csv',b,'/evidence/containment-policy.txt','Niezależna weryfikacja izolacji: wszystkie 5 kontroli PASS pozwala MONITOR, choćby jedna FAIL wymaga ESCALATE. Raport SESSION|LICZBA_FAIL|DECYZJA.');
  ans:=array[sessionid||'|'||gap,sessionid||'|3|'||total,sessionid||'|'||bad||'|'||case when bad=0 then 'MONITOR' else 'ESCALATE' end];
 elsif m=54 then
  -- SHA-256 chain: digest = SHA256(prev + "|" + id + "|" + payload), trusted genesis and anchor.
  prev:=repeat('0',64);a:='seq,id,prev,payload,digest';suspect:=3+get_byte(h,1)%7;
  for i in 1..12 loop
   id:='L-'||tag||'-'||lpad(i::text,2,'0');payload:='audit-'||get_byte(h,i)||'-'||i;
   actual:=encode(sha256(convert_to(prev||'|'||id||'|'||payload,'UTF8')),'hex');
   a:=a||chr(10)||format('%s,%s,%s,%s,%s',i,id,prev,case when i=suspect then payload||'-changed' else payload end,actual);
   if i=suspect then targetid:=id;end if;prev:=actual;
  end loop;
  files:=jsonb_build_object('/evidence/ledger.csv',a,'/evidence/chain-policy.txt','Zaufany początek: 64 zera. Każdy digest = SHA256(UTF-8: prev|id|payload), bez końca linii. Prev ma odpowiadać poprzedniemu zapisanemu digest. Wskaż pierwszy rekord z niepoprawnym skrótem lub łączem. Raport ID_REKORDU|SEQ.');
  -- Trusted backup variants: require both intact content and trusted externally supplied anchor.
  nextfiles:=jsonb_build_object('/evidence/anchor.txt','LAST='||prev,'/evidence/recovery-policy.txt','Wybierz kopię, w której wszystkie skróty i łącza są poprawne oraz ostatni digest jest równy LAST w zaufanej kotwicy. Raport NAZWA_PLIKU (bez ścieżki)|LAST.');
  j:=1+get_byte(h,3)%3;
  for k in 1..3 loop
   b:='seq,id,prev,payload,digest';prev:=repeat('0',64);
   for i in 1..12 loop
    id:='L-'||tag||'-'||lpad(i::text,2,'0');payload:='audit-'||get_byte(h,i)||'-'||i;
    if k<>j and i=2 then payload:=payload||'-alternate-'||k;end if;
    actual:=encode(sha256(convert_to(prev||'|'||id||'|'||payload,'UTF8')),'hex');
    b:=b||chr(10)||format('%s,%s,%s,%s,%s',i,id,prev,payload,actual);prev:=actual;
   end loop;
   id:='backup-'||k||'.csv';nextfiles:=nextfiles||jsonb_build_object('/evidence/'||id,b);
   if k=j then goodid:=id;digest:=prev;end if;
  end loop;
  c:='source,record,status';bad:=get_byte(h,4)%3;
  for i in 1..6 loop c:=c||chr(10)||format('SRC-%s,%s,%s',i,targetid,case when i<=bad then 'MISSING' else 'CONFIRMED' end);end loop;
  finalfiles:=jsonb_build_object('/evidence/independent.csv',c,'/evidence/decision.txt','Zgodność kopii nie potwierdza prawdziwości zdarzenia. Wymagaj wszystkich 6 niezależnych źródeł CONFIRMED. Raport ID_REKORDU|LICZBA_MISSING|RESTORE albo HOLD.');
  ans:=array[targetid||'|'||suspect,goodid||'|'||digest,targetid||'|'||bad||'|'||case when bad=0 then 'RESTORE' else 'HOLD' end];
 elsif m=55 then
  -- A deliberately small virtual disk format: hex-encoded ASCII sectors; no actual OS mount.
  a:='partition,start_sector,sectors,type,mode';offv:=4+d;lenv:=8;
  a:=a||chr(10)||format('P-%s-A,0,%s,BOOT,RO',tag,offv)||chr(10)||format('P-%s-B,%s,8,EVIDENCE,RO',tag,offv)||chr(10)||format('P-%s-C,%s,4,TEMP,RW',tag,offv+8);
  files:=jsonb_build_object('/evidence/partitions.csv',a,'/evidence/mount-policy.txt','Format GENESIS VDISK, sektor 32 bajty. Wybierz partycję EVIDENCE tylko RO. Zakres w bajtach: start_sector*32, sectors*32. Raport ID_PARTYCJI|OFFSET_BYTES|LENGTH_BYTES.');
  startv:=offv*32;targetid:='P-'||tag||'-B';suspect:=1+get_byte(h,1)%6; b:='file,offset,length,status';
  for i in 1..6 loop
   id:='F-'||tag||'-'||lpad(i::text,2,'0');payload:=rpad(case when i=suspect then 'CASE='||tag||';TYPE=EXPORT' else 'CASE='||tag||';TYPE=NOTE-'||i end,32,' ');
   imagehex:=imagehex||encode(convert_to(payload,'UTF8'),'hex');
   b:=b||chr(10)||format('%s,%s,32,%s',id,(i-1)*32,case when i=suspect then 'DELETED' else 'ACTIVE' end);
   if i=suspect then goodid:=id;digest:=encode(sha256(convert_to(payload,'UTF8')),'hex');end if;
  end loop;
  imagehex:=repeat('00',startv)||imagehex||repeat('00',64)||repeat('00',128);
  nextfiles:=jsonb_build_object('/evidence/disk.hex',imagehex,'/evidence/index.csv',b,'/evidence/extract-policy.txt',format('Zamontuj wirtualnie partycję %s przez vread. Offset pliku w index.csv jest względny względem początku partycji. Znajdź rekord DELETED z TYPE=EXPORT. Oblicz SHA256 dokładnie 32 bajtów, łącznie z końcowymi spacjami. Raport ID_PLIKU|SHA256.',targetid));
  c:='copy,sha256,receipt';
  for i in 1..4 loop
   id:='REP-'||tag||'-'||i;
   actual:=case when i=1 or i=2 then digest else encode(sha256(convert_to('decoy-'||tag||i,'UTF8')),'hex') end;
   c:=c||chr(10)||format('%s,%s,%s',id,actual,case when i=2 then 'MISSING' else 'SIGNED' end);
  end loop;
  finalfiles:=jsonb_build_object('/evidence/reports.csv',c,'/evidence/release-policy.txt','Wybierz jedyną kopię raportową zgodną z obliczonym SHA-256 i SIGNED. Raport ID_PLIKU|ID_KOPII|PRESERVE.');
  ans:=array[targetid||'|'||startv||'|256',goodid||'|'||digest,goodid||'|REP-'||tag||'-1|PRESERVE'];
 else raise exception 'Unsupported trust lab';end if;
 return jsonb_build_object('files',files,'stage2',nextfiles,'stage3',finalfiles,'answers',ans,'review','Porównaj politykę z dowodami i potwierdź wynik niezależną próbą. Raporty: '||array_to_string(ans,' → '));
end $$;
revoke all on function agc_ctf_private.console_case_trust(integer,text) from public,anon,authenticated;
do $migration$
declare patch record; target regprocedure; def text;
begin
 for patch in select * from(values
 ('console_case','if m between 50 and 52 then','if m between 53 and 55 then return agc_ctf_private.console_case_trust(m,secret);end if; if m between 50 and 52 then'),
 ('shadow_case','m between 44 and 52','m between 44 and 55'),
 ('agc_ctf','between 13 and 52','between 13 and 55'),('agc_ctf','between 26 and 52','between 26 and 55'),
 ('agc_ctf_help','between 26 and 52','between 26 and 55'),
 ('agc_ctf_help','case p_mission when 50',$h$case p_mission when 53 then (array['Połącz trzy źródła po session i device.','Sprawdź kolejność oraz okno 8 sekund.','Filtruj COMPLETE dla właściwej sesji, nie dla użytkownika.','Każda FAIL w teście izolacji wymaga eskalacji.'])[lvl] when 54 then (array['Zacznij od zaufanego prev z 64 zer.','Przelicz SHA256 bez końca linii i porównaj łącza.','Poprawny wewnętrznie łańcuch nie wystarcza: sprawdź LAST.','Brak niezależnego źródła blokuje odbiór.'])[lvl] when 55 then (array['Sektor ma 32 bajty; przelicz zakres partycji.','Dodaj offset pliku do początku partycji.','vread i vhash pracują na bajtach, zachowaj spacje.','Porównaj skrót i pokwitowanie kopii raportowej.'])[lvl] when 50$h$),
 ('agc_ctf_operation_stage','between 13 and 52','between 13 and 55'),('agc_ctf_operation_stage','49,50,51,52 then','49,50,51,52,53,54,55 then'),('agc_ctf_operation_stage','between 44 and 52','between 44 and 55'),
 ('agc_ctf_stage_catalog','between 2 and 52','between 2 and 55'),('agc_ctf_foundation_report','between 1 and 52','between 1 and 55'),('record_assessment_stage','between 1 and 52','between 1 and 55')
 )v(fn,old,new) loop
 select oid::regprocedure into strict target from pg_proc where pronamespace='agc_ctf_private'::regnamespace and proname=patch.fn;
 def:=pg_get_functiondef(target);if strpos(def,patch.old)=0 then raise exception 'Unexpected implementation %: %',target,patch.old;end if;execute replace(def,patch.old,patch.new);
 end loop;
end $migration$;
insert into agc_ctf_private.operation_catalog(mission,title,difficulty,ready) values (53,'Session Mosaic',8,true),(54,'Ledger Eclipse',8,true),(55,'Read-only Vault',9,true);
insert into agc_ctf_private.nice_statement_220 values ('T1102','Identify intrusions'),('S0109','Skill in identifying hidden patterns or relationships'),('K0817','Knowledge of event correlation tools and techniques'),('T1103','Analyze intrusions'),('S0402','Skill in verifying data'),('K1147','Knowledge of data integrity principles and practices'),('T1382','Mount a drive image'),('S0757','Skill in verifying the integrity of files'),('K1092','Knowledge of digital forensics tools and techniques') on conflict do nothing;
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values
 (53,1,'nice','K0817','session-correlation',1,10,8),(53,1,'nice','S0109','multi-source-pattern',1,10,8),(53,2,'nice','T1102','intrusion-impact',1,10,8),(53,3,'ecsf','tasks:Identify, analyse, mitigate and communicate cybersecurity incidents','containment-verdict',1,10,8),
 (54,1,'nice','S0402','hash-chain-recalculation',1,10,8),(54,2,'nice','K1147','trusted-anchor',1,10,8),(54,3,'nice','T1103','corroboration',1,10,8),(54,3,'ecsf','tasks:Document incident results analysis and incident handling actions','ledger-verdict',1,10,8),
 (55,1,'nice','T1382','virtual-read-only-mount',1,10,9),(55,1,'nice','K1092','virtual-disk-geometry',1,10,9),(55,2,'nice','S0757','raw-byte-verification',1,10,9),(55,3,'ecsf','skills:Collect information while preserving its integrity','evidence-verdict',1,10,9);
