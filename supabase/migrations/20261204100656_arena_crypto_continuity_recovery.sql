-- CR-007 is a synthetic release-log recovery exercise; it never touches a real release.
alter function agc_ctf_private.crypto_manifest(integer,text) rename to crypto_manifest_first_six;
create function agc_ctf_private.crypto_manifest(m integer,seed text) returns jsonb
language plpgsql immutable strict set search_path='' as $case$
declare h bytea:=sha256(convert_to(seed||':restore-continuity','UTF8'));
 trace_ids text[]; checkpoint_ids text[]; cut int:=3+get_byte(h,0)%3; width int:=6+get_byte(h,1)%2;
 missing_seal boolean:=get_byte(h,2)%2=0; replay_ok boolean:=get_byte(h,3)%3<>0; audit_ok boolean:=get_byte(h,4)%2=0;
 locked text; first_recheck text; tail_id text; entries text; checkpoints text; answer text[]; decision text;
begin
 if m between 1 and 6 then return agc_ctf_private.crypto_manifest_first_six(m,seed);end if;
 if m<>7 then raise exception 'Brak misji';end if;
 select array_agg('V'||(20+x) order by md5(seed||':entry:'||x)) into trace_ids from generate_series(1,7)x;
 select array_agg('Q'||(40+x) order by md5(seed||':checkpoint:'||x)) into checkpoint_ids from generate_series(1,5)x;
 locked:=trace_ids[cut-1];first_recheck:=trace_ids[cut];tail_id:=trace_ids[width];
 select string_agg(format('%s;%s;%s;%s;%s',
  trace_ids[x],coalesce(trace_ids[x-1],'KOTWICA'),'PROD',
  case when x=cut and missing_seal then 'BRAK' else 'OK' end,
  case when x=cut and not missing_seal then 'BRAK' else 'OK' end),chr(10) order by x)
 into entries from generate_series(1,width)x;
 select string_agg(row_data,chr(10) order by md5(seed||row_data)) into checkpoints from unnest(array[
  format('%s;%s;%s;%s;PROD;OK;AUDYT+ARCHIWUM',checkpoint_ids[1],locked,first_recheck,tail_id),
  format('%s;%s;%s;%s;PROD;OK;AUDYT+ARCHIWUM',checkpoint_ids[2],locked,first_recheck,trace_ids[width-1]),
  format('%s;%s;%s;%s;PROD;OK;AUDYT+AUDYT',checkpoint_ids[3],locked,first_recheck,tail_id),
  format('%s;%s;%s;%s;PROD;OK;AUDYT+ARCHIWUM',checkpoint_ids[4],trace_ids[cut-2],first_recheck,tail_id),
  format('%s;%s;%s;%s;LAB;OK;AUDYT+ARCHIWUM',checkpoint_ids[5],locked,first_recheck,tail_id)
 ]) q(row_data);
 decision:=case when not replay_ok then 'WSTRZYMAJ|ODTWORZENIE' when not audit_ok then 'WSTRZYMAJ|AUDYT' else 'WZNOW|'||tail_id end;
 answer:=array[locked||'|'||first_recheck,'IZOLUJ>'||checkpoint_ids[1]||'>ODTWORZ>ZWERYFIKUJ',decision];
 return jsonb_build_object('title','CR-007 · Przerwana ciągłość','level',8,'category','Cryptography',
  'brief','Po awarii dziennik publikuje dalsze wpisy, ale nie wiadomo, od kiedy utracił ciągłość. Odtwórz granicę zaufania, ułóż procedurę wznowienia i odbierz wynik z niezależnym audytorem.',
  'files',jsonb_build_object(
   '01-protokol.txt','Pierwsza pozycja jest zaufaną kotwicą. Czytaj zapis w kolejności; w PROD potrzebujesz pieczęci i potwierdzenia. Po pierwszym braku nie odzyskasz zaufania samymi późniejszymi poprawnymi wpisami. Procedura: izoluj publikację, użyj zgodnego punktu odzysku, odtwórz odcinek, zweryfikuj wynik. Punkt odzysku musi zaczynać się od pierwszego wpisu do ponownej weryfikacji, obejmować końcowy wpis PROD i wskazywać ostatnią zaufaną bazę. Wymaga pieczęci OK oraz dwóch różnych źródeł: AUDYT i ARCHIWUM.',
   '02-rejestr-ciaglosci.csv','ID;POPRZEDNIK;ZAKRES;PIECZEC;POTWIERDZENIE'||chr(10)||entries,
   '03-punkty-odzysku.csv','ID;BAZA;START;KONIEC;ZAKRES;PIECZEC;ZRODLA'||chr(10)||checkpoints,
   '04-proba-odbiorowa.txt',format('Po odtworzeniu %s: zgodność treści %s. Niezależny audyt potwierdzenia: %s. Do wznowienia potrzebne są oba wyniki OK. Gdy oba zawodzą, pierwszeństwo ma błąd odtworzenia.',tail_id,case when replay_ok then 'OK' else 'BLAD' end,case when audit_ok then 'OK' else 'BLAD' end)),
  'prompts',array['Podaj OSTATNI_ZAUFANY|PIERWSZY_DO_PONOWNEJ_WERYFIKACJI.','Podaj cztery działania w kolejności, np. IZOLUJ>Q00>ODTWORZ>ZWERYFIKUJ.','Podaj WZNOW|ID_KONCOWEGO_WPISU, WSTRZYMAJ|ODTWORZENIE albo WSTRZYMAJ|AUDYT.'],
  'hints',array['Przewijaj wpisy od zaufanej kotwicy, bez sortowania ich po ID.','Jeden brak unieważnia założenie o zaufaniu do późniejszych wpisów.','Punkt naprawy musi zgadzać się w bazie, zakresie, końcu i obu źródłach.','Odtworzenie nie jest wznowieniem: sprawdź niezależny odbiór.'],
  'answers',answer,'review',format('Ostatni zaufany stan to %s. Ponowną weryfikację trzeba zacząć od %s. Tylko %s pokrywa cały okres na właściwej bazie i w wymaganym zakresie. Decyzja po próbie odbiorowej: %s.',locked,first_recheck,checkpoint_ids[1],decision));
end $case$;
revoke all on function agc_ctf_private.crypto_manifest(integer,text) from public,anon,authenticated;
alter table agc_ctf_private.bin_progress drop constraint bin_progress_mission_check,add check(mission between 1 and 10);
do $migration$
declare d text;
begin
 d:=pg_get_functiondef('agc_ctf_private.genesis_single_cases()'::regprocedure);
 if strpos(d,'generate_series(1,6)i')=0 then raise exception 'Unexpected single catalog';end if;
 execute replace(d,'generate_series(1,6)i','generate_series(1,7)i');
 d:=pg_get_functiondef('public.genesis_crypto_stage(int,int,text,boolean)'::regprocedure);
 if strpos(d,'not between 4 and 9')=0 or strpos(d,$old$'accepted',ok,'solvedPacks'$old$)=0 then raise exception 'Unexpected single grading';end if;
 d:=replace(d,'not between 4 and 9','not between 4 and 10');
 d:=replace(d,$old$'accepted',ok,'solvedPacks'$old$,$new$'accepted',ok,'files',case when p_mission=10 and p.step=0 then (c->'files')-'03-punkty-odzysku.csv'-'04-proba-odbiorowa.txt' when p_mission=10 and p.step=1 then (c->'files')-'04-proba-odbiorowa.txt' else c->'files' end,'solvedPacks'$new$);
 execute d;
 d:=pg_get_functiondef('arena2035.catalog()'::regprocedure);
 if strpos(d,$old$Pakiet minimalny","category":"Cryptography","difficulty":8}]'::jsonb$old$)=0 then raise exception 'Unexpected arena catalog';end if;
 execute replace(d,$old$Pakiet minimalny","category":"Cryptography","difficulty":8}]'::jsonb$old$,
  $new$Pakiet minimalny","category":"Cryptography","difficulty":8},{"id":1007,"title":"CR-007 · Przerwana ciągłość","category":"Cryptography","difficulty":8}]'::jsonb$new$);
 d:=pg_get_functiondef('arena2035.case_data(integer,uuid)'::regprocedure);
 if strpos(d,'between 1001 and 1006')=0 then raise exception 'Unexpected arena case bounds';end if;
 execute replace(d,'between 1001 and 1006','between 1001 and 1007');
 d:=pg_get_functiondef('public.agc_arena_match(text,jsonb)'::regprocedure);
 if strpos(d,'between 1001 and 1006')=0 or strpos(d,'m in (1003,1004,1005,1006)')=0
   or strpos(d,$old$'files',pack->'files','solvedPacks'$old$)=0 then raise exception 'Unexpected multiplayer grading';end if;
 d:=replace(replace(d,'between 1001 and 1006','between 1001 and 1007'),'m in (1003,1004,1005,1006)','m in (1003,1004,1005,1006,1007)');
 d:=replace(d,$old$'files',pack->'files','solvedPacks'$old$,$new$'files',case when m=1007 and next_stage=1 then (pack->'files')-'03-punkty-odzysku.csv'-'04-proba-odbiorowa.txt' when m=1007 and next_stage=2 then (pack->'files')-'04-proba-odbiorowa.txt' else pack->'files' end,'solvedPacks'$new$);
 execute d;
end $migration$;
