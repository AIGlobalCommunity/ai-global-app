-- Three individualized analytic exercises. Answer keys stay in the private schema.
create function agc_ctf_private.console_case_intelligence(m integer, secret text)
returns jsonb language plpgsql immutable strict set search_path='' as $$
declare
 h bytea:=sha256(convert_to(secret||':intel:'||m,'UTF8')); tag text:=upper(substr(encode(h,'hex'),1,5));
 files jsonb; second jsonb; third jsonb; answers text[]; review text;
 a text; b text; c text; key text; label text; origin text;
 i int; j int; n int; pos int; val int; src int; winner int:=1+get_byte(h,0)%4;
 ids text[]:=array['NORTH','EAST','SOUTH','WEST']; names text[]:=array['SYNC','REPLAY','SERVICE','MANUAL'];
 number int; margin int; decision text; keep int:=0; probe int:=1+get_byte(h,1)%3;
begin
 if m=59 then
  a:='report,sector,origin,verified,age_h'; b:='origin,lineage';
  for i in 1..4 loop
   for j in 1..6 loop
    key:='SRC-'||tag||'-'||i||j;
    src:=case when j<=3 then (case when i=winner then j else 1+(j%2) end) when j=4 then 1 else j end;
    origin:='F-'||tag||'-'||i||src;
    a:=a||chr(10)||concat_ws(',',format('R-%s-%s',tag,i*10+j),ids[i],key,case when j=5 then 'NO' else 'YES' end,case when j=6 then 30 else get_byte(h,i+j)%20 end);
    b:=b||chr(10)||concat_ws(',',key,origin);
   end loop;
  end loop;
  files:=jsonb_build_object('/evidence/reports.csv',a,'/evidence/origins.csv',b,'/evidence/desk.txt','Biuro ostrzegania: depesze są przedrukowywane pod innymi nazwami. Łącz origin z rejestrem lineage. Za niezależne potwierdzenie uznaj jedną rodzinę zweryfikowanych źródeł o wieku <=24 h. Alarm od trzech rodzin. Wskaż sektor i liczbę rodzin.');
  b:='ticket,sector,lineage,action,signature';key:='F-'||tag||'-'||winner||probe;
  for j in 1..8 loop
   b:=b||chr(10)||concat_ws(',',format('Q-%s-%s',tag,j),ids[case when j=4 then winner else 1+winner%4 end],case when j=4 then key else 'F-'||tag||'-'||(1+winner%4)||1 end,'WITHDRAW',case when j in (2,6) then 'INVALID' else 'VALID' end);
  end loop;
  second:=jsonb_build_object('/evidence/corrections.csv',b,'/evidence/appeal.txt','Wróć do sektora alarmowego. Ważny podpis WITHDRAW wycofuje całą rodzinę. Policz od nowa i podejmij decyzję WATCH dla <3, ALERT dla >=3.');
  n:=get_byte(h,3)%2;
  c:='origin,lineage,verified,age_h';for j in 1..5 loop
   c:=c||chr(10)||concat_ws(',','UPDATE-'||j,case when j=3 and n=1 then 'FIELD-'||tag else 'F-'||tag||'-'||winner||(1+probe%3) end,case when j=5 then 'NO' else 'YES' end,j);
  end loop;
  third:=jsonb_build_object('/evidence/dispatch.csv',c,'/evidence/handover.txt','Dyżurny otrzymał pięć meldunków o tym samym sektorze. Dolicz wyłącznie nowe niezależne rodziny spełniające pierwotne kryteria. Raport sektor|liczba rodzin po aktualizacji|WATCH albo ALERT.');
  answers:=array[ids[winner]||'|3',key||'|2|WATCH',concat_ws('|',ids[winner],2+n,case when n=1 then 'ALERT' else 'WATCH' end)];
  review:='Powtarzanie informacji w wielu kanałach nie podnosi jej niezależności. Zachowaj pochodzenie także po korekcie.';
 elsif m=60 then
  a:='hypothesis,signal,expected';b:='signal,observed,quality';
  -- Four competing explanations. Only verified evidence can exclude one.
  for i in 1..4 loop
   for j in 1..5 loop
    val:=case when j<=2 then ((i-1)/2+j)%2 when j=3 then i%2 when j=4 then (i+1)%2 else (i/2)%2 end;
    a:=a||chr(10)||concat_ws(',',names[i],'S-'||tag||'-'||j,val);
    if i=winner then b:=b||chr(10)||concat_ws(',','S-'||tag||'-'||j,case when j>2 then 1-val else val end,case when j<=2 then 'SIGNED' else 'HEARSAY' end);end if;
   end loop;
  end loop;
  files:=jsonb_build_object('/evidence/models.csv',a,'/evidence/first-shift.csv',b,'/evidence/case.txt','Zatrzymano transfer dokumentu. Cztery wyjaśnienia pasują do opisu operatora. Wyklucz hipotezę po jednej sprzeczności ze źródłem SIGNED. HEARSAY służy wyłącznie do planowania pomiaru. Podaj dwie nadal możliwe hipotezy alfabetycznie.');
  pos:=1+2*((winner-1)/2);
  key:='TEST-'||tag||'-'||probe;
  b:='test,signal,cost,available';for j in 1..5 loop
   b:=b||chr(10)||concat_ws(',','TEST-'||tag||'-'||j,'S-'||tag||'-'||case when j=probe then 3 when j=4 then 4 when j=5 then 3 else 1 end,case when j=4 then 9 else 2 end,case when j=5 then 'NO' else 'YES' end);
  end loop;
  second:=jsonb_build_object('/evidence/probes.csv',b,'/evidence/experiment.txt','Wybierz najtańszy dostępny test o przeciwnych przewidywaniach dla dwóch pozostałych hipotez. Raport ID testu|ID sygnału|koszt.');
  c:='signal,observed,quality'||chr(10)||concat_ws(',','S-'||tag||'-3',winner%2,'SIGNED')||chr(10)||concat_ws(',','S-'||tag||'-4',winner%2,'HEARSAY');
  third:=jsonb_build_object('/evidence/sealed.csv',c,'/evidence/conclusion.txt','Połącz nowy podpisany pomiar z pierwotnymi. Podaj zwycięską hipotezę, odrzuconą finalistkę i ID sygnału rozstrzygającego.');
  answers:=array[least(names[pos],names[pos+1])||'|'||greatest(names[pos],names[pos+1]),concat_ws('|',key,'S-'||tag||'-3',2),concat_ws('|',names[winner],names[case when winner=pos then pos+1 else pos end],'S-'||tag||'-3')];
  review:='Test rozstrzygający ma odmienne przewidywania dla obu hipotez. Zgodne pogłoski nie zastępują podpisanego pomiaru.';
 elsif m=61 then
  a:='sector,window,alerts,requests,quality';
  for i in 1..4 loop
   for j in 1..6 loop
    number:=(2+get_byte(h,i+j)%7)*1000;val:=case when j<=3 then i+2 when i=winner then 3*(i+2) else i+2 end;
    a:=a||chr(10)||concat_ws(',',ids[i],case when j<=3 then 'BASE' else 'NOW' end,number/1000*val,number,'VALID');
   end loop;
   a:=a||chr(10)||concat_ws(',',ids[i],'NOW',90,100,'REPLAY');
  end loop;
  files:=jsonb_build_object('/evidence/windows.csv',a,'/evidence/watch.txt','Monitorujesz cztery sektory. Wyklucz REPLAY. W każdym oknie policz 1000 × suma alarmów / suma żądań. Do analizy trafia sektor z co najmniej dwukrotnym wzrostem. Raport sektor|wskaźnik BASE|wskaźnik NOW na tysiąc.');
  b:='ticket,sector,alerts,disposition';keep:=0;
  for j in 1..12 loop
   val:=1+get_byte(h,j)%6;label:=case when j%3=0 then 'SIMULATION' when j%4=0 then 'DUPLICATE' else 'CONFIRMED' end;
   if j%5<>0 and label='CONFIRMED' then keep:=keep+val;end if;
   b:=b||chr(10)||concat_ws(',','T-'||tag||'-'||j,ids[case when j%5=0 then 1+winner%4 else winner end],val,label);
  end loop;
  second:=jsonb_build_object('/evidence/triage.csv',b,'/evidence/escalation.txt','Dyżurny zweryfikował osobną próbę alarmów. Dla sektora z etapu 1 zsumuj alerts tylko dla CONFIRMED. Próg eskalacji wynosi 20. Raport sektor|suma|ESCALATE albo OBSERVE.');
  c:='channel,expected,received,alerts';n:=0;number:=0;
  for j in 1..5 loop
   val:=80+get_byte(h,12+j)%21;if val<90 then n:=n+1;end if;number:=number+val;
   c:=c||chr(10)||concat_ws(',','CH-'||tag||'-'||j,100,val,0);
  end loop;
  third:=jsonb_build_object('/evidence/coverage.csv',c,'/evidence/closure.txt','Po zmianie dyżuru liczba alarmów spadła do zera. Zamknięcie wymaga >=90% pokrycia każdego kanału. Podaj sumę received, liczbę kanałów poniżej progu i CLOSE albo KEEP_OPEN.');
  answers:=array[concat_ws('|',ids[winner],winner+2,3*(winner+2)),concat_ws('|',ids[winner],keep,case when keep>=20 then 'ESCALATE' else 'OBSERVE' end),concat_ws('|',number,n,case when n=0 then 'CLOSE' else 'KEEP_OPEN' end)];
  review:='Wolumen ruchu zmienia interpretację liczby alarmów. Cisza w kanale o niepełnej telemetrii nie wystarcza do zamknięcia obserwacji.';
 else raise exception 'Unsupported intelligence lab';end if;
 return jsonb_build_object('files',files,'stage2',second,'stage3',third,'answers',answers,'review',review||' Raporty: '||array_to_string(answers,' → '));
end $$;
revoke all on function agc_ctf_private.console_case_intelligence(integer,text) from public,anon,authenticated;
do $migration$
declare patch record;target regprocedure;def text;
begin
 for patch in select * from(values
 ('console_case','if m between 56 and 58 then','if m between 59 and 61 then return agc_ctf_private.console_case_intelligence(m,secret);end if; if m between 56 and 58 then'),
 ('shadow_case','m between 44 and 58','m between 44 and 61'),
 ('agc_ctf','between 13 and 58','between 13 and 61'),('agc_ctf','between 26 and 58','between 26 and 61'),
 ('agc_ctf_help','between 26 and 58','between 26 and 61'),
 ('agc_ctf_help','case p_mission when 56',$h$case p_mission when 59 then (array['Wiek i podpis sprawdź przed grupowaniem.','Nazwy wydawców mogą wskazywać tę samą rodzinę.','Wycofanie rodziny unieważnia wszystkie jej przedruki.','W aktualizacji policz wyłącznie nowe rodziny.'])[lvl] when 60 then (array['Pogłoski nie eliminują modelu.','Zachowaj modele bez sprzeczności z podpisanym zapisem.','Porównaj przewidywania obu finalistek i dostępność testu.','Połącz oba podpisane zbiory pomiarów.'])[lvl] when 61 then (array['Odrzuć odtworzoną telemetrię.','Sumuj liczniki przed dzieleniem.','W próbce walidacyjnej zsumuj tylko CONFIRMED dla wyróżnionego sektora.','Próg pokrycia obowiązuje każdy kanał osobno.'])[lvl] when 56$h$),
 ('agc_ctf_operation_stage','between 13 and 58','between 13 and 61'),('agc_ctf_operation_stage','56,57,58 then','56,57,58,59,60,61 then'),('agc_ctf_operation_stage','between 44 and 58','between 44 and 61'),
 ('agc_ctf_stage_catalog','between 2 and 58','between 2 and 61'),('agc_ctf_foundation_report','between 1 and 58','between 1 and 61'),('record_assessment_stage','between 1 and 58','between 1 and 61')
 )v(fn,old,new) loop
 select oid::regprocedure into strict target from pg_proc where pronamespace='agc_ctf_private'::regnamespace and proname=patch.fn;
 def:=pg_get_functiondef(target);if strpos(def,patch.old)=0 then raise exception 'Unexpected implementation %: %',target,patch.old;end if;execute replace(def,patch.old,patch.new);
 end loop;
end $migration$;
insert into agc_ctf_private.operation_catalog(mission,title,difficulty,ready) values (59,'Echo Desk',8,true),(60,'Hypothesis Room',8,true),(61,'Quiet Watch',8,true);
insert into agc_ctf_private.nice_statement_220 values ('K0980','Knowledge of intelligence collection sources'),('S0712','Skill in evaluating data source quality'),('T0685','Evaluate threat decision-making processes'),('K0658','Knowledge of cognitive biases'),('S0443','Skill in mitigating cognitive biases'),('T0845','Identify cyber threat tactics and methodologies'),('K1009','Knowledge of threat intelligence principles and practices'),('S0852','Skill in performing cyber defense trend analysis'),('T1767','Monitor threat activities') on conflict do nothing;
insert into agc_ctf_private.assessment_stage_map(mission,stage,framework,element_id,facet,assessment_version,weight,difficulty) values (59,1,'nice','K0980','source-lineage-1',1,10,8),(59,2,'nice','S0712','source-lineage-2',1,10,8),(59,3,'nice','T0685','source-lineage-3',1,10,8),(59,3,'ecsf','tasks:Produce actionable reports based on threat intelligence data','source-lineage-3',1,10,8),(60,1,'nice','K0658','hypothesis-test-1',1,10,8),(60,2,'nice','S0443','hypothesis-test-2',1,10,8),(60,3,'nice','T0845','hypothesis-test-3',1,10,8),(60,3,'ecsf','knowledge:Threat actors Tactics, Techniques and Procedures (TTPs)','hypothesis-test-3',1,10,8),(61,1,'nice','K1009','traffic-baseline-1',1,10,8),(61,2,'nice','S0852','traffic-baseline-2',1,10,8),(61,3,'nice','T1767','traffic-baseline-3',1,10,8),(61,3,'ecsf','tasks:Produce actionable reports based on threat intelligence data','traffic-baseline-3',1,10,8);
