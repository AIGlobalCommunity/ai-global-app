-- Finalize release of the six synthetic forensic labs after validation.
do $release_fix$
declare f text; patched text;
begin
 f:=pg_get_functiondef('agc_ctf_private.field_case(integer,text)'::regprocedure);
 patched:=replace(f,'then b else a end);end loop;', 'then a+256 else a end);end loop;');
 if patched=f then raise exception 'OP079 serial discriminator not found'; end if;
 execute patched;
 f:=pg_get_functiondef((select oid from pg_proc where pronamespace='agc_ctf_private'::regnamespace and proname='agc_ctf_help'));
 patched:=replace(f,$old$case p_mission when 76 then$old$,$new$case p_mission
 when 79 then (array['Zestaw numer seryjny z dokumentem i odrzuć tryb RW.','Uporządkuj odcinki według pierwszego bajtu i zsumuj ich długość.','Oblicz SHA-256 każdej kopii i porównaj z protokołem źródła.','Pokwitowanie musi spełniać równocześnie trzy warunki odbioru.'])[lvl]
 when 80 then (array['Od odczytów lokalnych odejmij wspólny czas wzorca.','Przelicz każdy zegar osobno na UTC, a dopiero potem sortuj.','Zestaw PID i tick uruchomienia. Sam PID nie identyfikuje instancji.','Zgoda dotyczy jednocześnie segmentu i rodzaju danych.'])[lvl]
 when 81 then (array['Użyj rozmiaru sektora logicznego i policz oba krańce przedziału.','Nieprzeczytany zakres zaczyna się po ostatnim sektorze pierwszego przebiegu.','Najpierw odrzuć próby bez blokady zapisu, potem policz brakujące sektory.','Zgodne skróty potwierdzają integralność pliku, nie kompletność odczytu.'])[lvl]
 when 76 then$new$);
 if patched=f then raise exception 'OP079–081 hint dispatch not found'; end if;
 execute patched;
end $release_fix$;
do $unique_source$
declare i int; p jsonb; lines text; wanted text; cnt int; actual text;
begin
 for i in 1..512 loop
  p:=agc_ctf_private.field_case(79,'release-unique-'||i);
  lines:=p->'files'->>'/evidence/1-records.txt';
  wanted:=substring(p->'files'->>'/evidence/1-reference.txt' from 'SN-[0-9]+');
  select count(*),min(split_part(line,' | ',1)) into cnt,actual
  from regexp_split_to_table(lines,chr(10)) line
  where split_part(line,' | ',2)='RO' and split_part(line,' | ',3)=wanted;
  if cnt<>1 or actual is distinct from p->'answers'->>0 then raise exception 'OP079 ambiguous source fixture %',i;end if;
 end loop;
end $unique_source$;
do $activate$
begin
 if (select count(*) from agc_ctf_private.operation_catalog where mission between 76 and 81)<>6 then raise exception 'Missing forensic lab';end if;
 update agc_ctf_private.operation_catalog set ready=true where mission between 76 and 81;
end $activate$;
