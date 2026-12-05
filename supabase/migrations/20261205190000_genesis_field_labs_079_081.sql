-- All identifiers, clocks, offsets and evidence are synthetic and per participant.
create function agc_ctf_private.field_case(m integer, secret text) returns jsonb
language plpgsql immutable strict set search_path='' as $$
declare
 h bytea:=sha256(convert_to(secret||':field:'||m,'UTF8'));
 stem text:=upper(substr(encode(h,'hex'),1,10));
 ids text[]; a int; b int; c int; n int; pos int; i int; stage int;
 rule text; answer text; evidence text; secondary text; sheet text; reference_file text;
 packet jsonb; result jsonb:='{}'; answers text[]:='{}'; payload text; fingerprint text;
begin
 if m not between 79 and 81 then raise exception 'Unknown field lab';end if;
 for stage in 1..4 loop
  n:=get_byte(h,stage); a:=200+get_byte(h,stage+4); b:=20+get_byte(h,stage+8); c:=5+get_byte(h,stage+12);
  pos:=1+n%3; ids:='{}'; packet:='{}';
  for i in 1..3 loop ids[i]:=stem||'-'||stage||'-'||i; end loop;
  sheet:='records.txt';reference_file:='reference.txt';
  case 10*m+stage
  when 791 then
   evidence:='device | mode | serial';secondary:='Nakaz obejmuje wyłącznie nośnik SN-'||a||'. Blokada zapisu musi działać.';
   for i in 1..3 loop evidence:=evidence||chr(10)||ids[i]||' | '||(case when i=pos%3+1 then 'RW' else 'RO' end)||' | SN-'||(case when i=(pos+1)%3+1 then b else a end);end loop;
   rule:='Wybierz identyfikator źródła zgodnego z nakazem i potwierdzoną blokadą zapisu.';answer:=ids[pos];
  when 792 then
   evidence:='extent | first_byte | length';secondary:='Eksport obejmuje trzy kolejne zakresy. Zgłoś ID w kolejności od początku obrazu i łączną długość.';
   evidence:=evidence||chr(10)||ids[1]||' | '||a||' | '||b||chr(10)||ids[2]||' | '||(a+b)||' | '||c||chr(10)||ids[3]||' | 0 | '||a;
   rule:='Odtwórz kolejność segmentów. Format ID|ID|ID|liczba_bajtów.';answer:=concat_ws('|',ids[3],ids[1],ids[2],a+b+c);
  when 793 then
   payload:='SOURCE/'||stem||'/'||a;fingerprint:=encode(sha256(convert_to(payload,'UTF8')),'hex');
   secondary:='Protokół źródła: SHA-256 '||fingerprint;evidence:='Pliki kandydatów (treść UTF-8 bez końcowego znaku nowej linii):';
   for i in 1..3 loop packet:=packet||jsonb_build_object('/evidence/'||ids[i]||'.img',payload||(case when i=pos then '' else '-'||i end));evidence:=evidence||chr(10)||ids[i]||'.img';end loop;
   rule:='W konsoli użyj sha256sum dla kopii. Oddaj ID zgodnej kopii i jej pełny skrót w formacie ID|SHA256.';answer:=ids[pos]||'|'||fingerprint;
  when 794 then
   evidence:='receipt | verified_copy | source_sealed | holder_signed';
   for i in 1..3 loop evidence:=evidence||chr(10)||ids[i]||' | YES | '||(case when i=pos%3+1 then 'NO' else 'YES' end)||' | '||(case when i=(pos+1)%3+1 then 'NO' else 'YES' end);end loop;
   secondary:='Polityka odbioru wymaga potwierdzenia kopii, zaplombowania źródła i podpisu depozytariusza.';
   rule:='Które pokwitowanie można dołączyć do dziennika wydania? Podaj ID.';answer:=ids[pos];
  when 801 then
   evidence:='sensor | local_seconds | event'||chr(10)||ids[1]||' | '||(a+b)||' | heartbeat'||chr(10)||ids[2]||' | '||(a+c)||' | heartbeat';
   secondary:='Wzorzec obu impulsów UTC: '||a||' sekund od początku dyżuru. Offset = lokalny minus UTC.';
   rule:='Skalibruj oba sensory. Podaj offset pierwszego i drugiego w kolejności raportu, oddzielone |.';answer:=b||'|'||c;
  when 802 then
   evidence:='event | clock | seconds'||chr(10)||ids[1]||' | A | '||(a+c+2)||chr(10)||ids[2]||' | B | '||(a+b+1)||chr(10)||ids[3]||' | UTC | '||(a+3);
   secondary:='A wyprzedza UTC o '||c||' s. B wyprzedza UTC o '||b||' s. Zdarzenia pochodzą z jednego okna obserwacji.';
   rule:='Ułóż trzy identyfikatory według skorygowanego czasu, najwcześniejszy pierwszy. Format ID|ID|ID.';answer:=concat_ws('|',ids[2],ids[1],ids[3]);
  when 803 then
   evidence:='capture | process_id | start_tick';
   for i in 1..3 loop evidence:=evidence||chr(10)||ids[i]||' | '||(case when i=pos%3+1 then a+1 else a end)||' | '||(case when i=(pos+1)%3+1 then b+1 else b end);end loop;
   secondary:='Próbka połączenia: PID='||a||', start_tick='||b||'. System ponownie wykorzystuje numery procesów.';
   rule:='Powiąż połączenie z właściwą instancją procesu. Podaj ID próbki i tick uruchomienia jako ID|tick.';answer:=ids[pos]||'|'||b;
  when 804 then
   evidence:='capture | segment | content | approval';
   for i in 1..3 loop evidence:=evidence||chr(10)||ids[i]||' | '||(case when i=pos%3+1 then 'BRAVO' else 'ALFA' end)||' | '||(case when i=(pos+1)%3+1 then 'BODY' else 'META' end)||' | A-'||a;end loop;
   secondary:='Zgoda dyżurnego A-'||a||' obejmuje metadane segmentu ALFA. Treści komunikacji pozostają poza zakresem.';
   rule:='Wybierz minimalną dopuszczalną próbkę do utrwalenia. Podaj ID|numer_zgody (z prefiksem A-).';answer:=ids[pos]||'|A-'||a;
  when 811 then
   evidence:='Zakres nakazu LBA: od '||a||' do '||(a+b-1)||' włącznie.';secondary:='Nośnik '||stem||': sektor logiczny 512 B, sektor fizyczny 4096 B. Obrazowanie adresowane logicznie.';
   rule:='Podaj offset bajtowy pierwszego sektora i długość odczytu w bajtach. Format offset|długość.';answer:=(a*512)||'|'||(b*512);
  when 812 then
   evidence:='pass | first_LBA | last_LBA_inclusive'||chr(10)||ids[1]||' | '||a||' | '||(a+b-1)||chr(10)||ids[2]||' | '||(a+b+c)||' | '||(a+b+c+15);
   secondary:='Zakres docelowy zaczyna się na '||a||' i kończy na '||(a+b+c+15)||'. Udokumentuj nieprzeczytany przedział przed próbą ponowną.';
   rule:='Podaj pierwszy brakujący LBA, ostatni brakujący LBA i liczbę brakujących sektorów. Oddziel |.';answer:=(a+b)||'|'||(a+b+c-1)||'|'||c;
  when 813 then
   evidence:='retry | unreadable_before | recovered | writeblock';
   for i in 1..3 loop evidence:=evidence||chr(10)||ids[i]||' | '||(b+c)||' | '||(case when i=pos then b else b+c end)||' | '||(case when i=pos then 'ON' else 'OFF' end);end loop;
   secondary:='Protokół dopuszcza wyłącznie próbę z aktywnym blokerem. Odzyskany sektor liczy się raz.';
   rule:='Podaj ID bezpiecznej próby i liczbę wciąż nieodczytanych sektorów jako ID|liczba.';answer:=ids[pos]||'|'||c;
  when 814 then
   evidence:='Raport obrazu '||stem||': długość '||((a+b)*512)||' B. Odczytane sektory: '||a||'. Zastąpione zerami: '||b||'. Skrót obrazu po zapisie i po odczycie zgodny.';
   secondary:='Decyzje: COMPLETE gdy odczytano każdy sektor, PARTIAL gdy udokumentowano wypełnienie, REJECT gdy odczyt kontrolny różni się od zapisu.';
   rule:='Zaklasyfikuj obraz i podaj ile bajtów raport musi oznaczyć jako zastępcze. Format decyzja|bajty.';answer:='PARTIAL|'||(b*512);
  end case;
  packet:=packet||jsonb_build_object('/evidence/'||stage||'-'||sheet,evidence,'/evidence/'||stage||'-'||reference_file,secondary,'/evidence/brief-'||stage||'.txt',rule);
  result:=result||jsonb_build_object(case when stage=1 then 'files' else 'stage'||stage end,packet);answers:=array_append(answers,answer);
 end loop;
 return result||jsonb_build_object('answers',answers,'review','Porównaj zapis źródłowy z niezależnym dokumentem odniesienia i udokumentuj ograniczenia wniosku.');
end $$;
revoke all on function agc_ctf_private.field_case(integer,text) from public,anon,authenticated;

do $wire$
declare r record; target regprocedure; def text;
begin
 for r in select * from (values
 ('console_case','if m between 76 and 78 then','if m between 79 and 81 then return agc_ctf_private.field_case(m,secret);end if; if m between 76 and 78 then'),
 ('shadow_case','between 44 and 78','between 44 and 81'),
 ('agc_ctf','between 13 and 78','between 13 and 81'),
 ('agc_ctf','between 26 and 78','between 26 and 81'),
 ('agc_ctf','between 76 and 78','between 76 and 81'),
 ('agc_ctf_help','between 26 and 78','between 26 and 81'),
 ('agc_ctf_operation_stage','between 13 and 78','between 13 and 81'),
 ('agc_ctf_operation_stage','74,75,76,77,78 then','74,75,76,77,78,79,80,81 then'),
 ('agc_ctf_operation_stage','between 76 and 78','between 76 and 81'),
 ('agc_ctf_stage_catalog','between 2 and 78','between 2 and 81'),
 ('agc_ctf_foundation_report','between 1 and 78','between 1 and 81'),
 ('record_assessment_stage','between 1 and 78','between 1 and 81'),
 ('campaign_score','between 76 and 78','between 76 and 81')
 ) as p(fn,old,new) loop
 select oid::regprocedure into strict target from pg_proc where pronamespace='agc_ctf_private'::regnamespace and proname=r.fn;
 def:=pg_get_functiondef(target);
 if strpos(def,r.old)=0 then raise exception 'Unexpected definition of %',target;end if;
 execute replace(def,r.old,r.new);
 end loop;
end $wire$;
insert into agc_ctf_private.operation_catalog(mission,title,difficulty,ready) values (79,'Mirror Bench',8,false);
insert into agc_ctf_private.nice_statement_220 values ('K0809','Knowledge of digital forensics data characteristics') on conflict do nothing;
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (79,1,'nice','K0809','field-79-1',1,10,8);
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (79,1,'ecsf','tasks:Preserve and protect digital evidence and make it available to authorised stakeholders','field-79-1',1,10,8);
insert into agc_ctf_private.nice_statement_220 values ('S0491','Skill in processing digital forensic data') on conflict do nothing;
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (79,2,'nice','S0491','field-79-2',1,10,8);
insert into agc_ctf_private.nice_statement_220 values ('K1163','Knowledge of forensic image processing tools and techniques') on conflict do nothing;
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (79,2,'nice','K1163','field-79-2',1,10,8);
insert into agc_ctf_private.nice_statement_220 values ('T1120','Create forensically sound duplicates of evidence') on conflict do nothing;
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (79,3,'nice','T1120','field-79-3',1,10,8);
insert into agc_ctf_private.nice_statement_220 values ('T0274','Create auditable evidence of security measures') on conflict do nothing;
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (79,4,'nice','T0274','field-79-4',1,10,8);
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (79,4,'ecsf','skills:Collect information while preserving its integrity','field-79-4',1,10,8);
insert into agc_ctf_private.operation_catalog(mission,title,difficulty,ready) values (80,'Clock Drift',8,false);
insert into agc_ctf_private.nice_statement_220 values ('S0482','Skill in performing forensic data analysis') on conflict do nothing;
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (80,1,'nice','S0482','field-80-1',1,10,8);
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (80,1,'ecsf','knowledge:Ethical cybersecurity organisation requirements','field-80-1',1,10,8);
insert into agc_ctf_private.nice_statement_220 values ('T0172','Perform real-time forensic analysis (e.g., using Helix in conjunction with LiveView)') on conflict do nothing;
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (80,2,'nice','T0172','field-80-2',1,10,8);
insert into agc_ctf_private.nice_statement_220 values ('K0809','Knowledge of digital forensics data characteristics') on conflict do nothing;
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (80,3,'nice','K0809','field-80-3',1,10,8);
insert into agc_ctf_private.nice_statement_220 values ('K0807','Knowledge of web mail tools and techniques') on conflict do nothing;
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (80,4,'nice','K0807','field-80-4',1,10,8);
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (80,4,'ecsf','tasks:Select and customise forensics testing, analysing and reporting techniques','field-80-4',1,10,8);
insert into agc_ctf_private.operation_catalog(mission,title,difficulty,ready) values (81,'Sector Atlas',8,false);
insert into agc_ctf_private.nice_statement_220 values ('K0770','Knowledge of system administration principles and practices') on conflict do nothing;
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (81,1,'nice','K0770','field-81-1',1,10,8);
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (81,1,'ecsf','knowledge:Testing procedures','field-81-1',1,10,8);
insert into agc_ctf_private.nice_statement_220 values ('S0491','Skill in processing digital forensic data') on conflict do nothing;
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (81,2,'nice','S0491','field-81-2',1,10,8);
insert into agc_ctf_private.nice_statement_220 values ('T1256','Perform forensically sound image collection') on conflict do nothing;
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (81,3,'nice','T1256','field-81-3',1,10,8);
insert into agc_ctf_private.nice_statement_220 values ('K1163','Knowledge of forensic image processing tools and techniques') on conflict do nothing;
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (81,4,'nice','K1163','field-81-4',1,10,8);
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (81,4,'ecsf','skills:Collect information while preserving its integrity','field-81-4',1,10,8);
