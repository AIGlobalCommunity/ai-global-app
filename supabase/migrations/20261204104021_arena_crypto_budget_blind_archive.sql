create function agc_ctf_private.crypto_budget(seed text) returns jsonb language plpgsql immutable strict set search_path='' as $f$
declare digest bytea:=sha256(convert_to(seed||':budget-cr009','UTF8')); h int:=1+get_byte(digest,0)%4; ids text[]; first_result text; next_result text; fix text; token text; branch text; probes text;
begin
 select array_agg('P'||n order by md5(seed||':probe:'||n)) into ids from generate_series(1,5)n;
 branch:=case when h<=2 then ids[2] else ids[3] end;
 first_result:=case when h<=2 then 'TAK' else 'NIE' end;
 next_result:=case when h in(1,3) then 'TAK' else 'NIE' end;
 fix:=(array['UZGODNIJ','ZAMROZ','WYCOFAJ','PRZEKAZ'])[h];
 token:='H'||h||'|'||fix;
 select string_agg(row_data,chr(10) order by row_data collate "C") into probes from unnest(array[
  ids[1]||';Rejestr porównawczy;1;TAK;TAK;NIE;NIE',
  ids[2]||';Weryfikacja lustra;2;TAK;NIE;NIE;NIE',
  ids[3]||';Niezależna kontrola klucza;2;NIE;NIE;TAK;NIE',
  ids[4]||';Pełny zrzut telemetrii;3;TAK;NIE;TAK;NIE',
  ids[5]||';Dostępność sondy;1;TAK;TAK;TAK;TAK'
 ]) q(row_data);
 return jsonb_build_object('title','CR-009 · Ograniczony budżet','level',8,'category','Cryptography','brief','Masz trzy żetony. Zaplanuj pomiary manifestu tak, by rozpoznać każdą z czterech usterek przed decyzją wydawniczą.',
 'files',jsonb_build_object('01-budzet-mandat.txt','Budżet wszystkich prób: 3 żetony. Projekt musi rozróżnić H1–H4 dla każdego możliwego wyniku, używając najwyżej dwóch prób. Wyniki w tabeli są przewidywaniami, nie telemetrią. H1: różnica między cache i rejestrem — UZGODNIJ. H2: rejestr potwierdził drugi tor — ZAMROZ. H3: niezgodność klucza — WYCOFAJ. H4: brak uprawnienia odbiorcy — PRZEKAZ do audytu.',
 '02-budzet-proby.csv','ID;SONDA;ZETONY;H1;H2;H3;H4'||chr(10)||probes,
 '03-budzet-telemetria.txt',format('Potwierdzona próba %s: %s. Pozostały 2 żetony. Wybierz próbę, która rozdzieli dwie pozostałe hipotezy.',ids[1],first_result),
 '04-budzet-decyzja.txt',format('Rzeczywisty wynik %s: %s. Bilans obu prób: 3/3 żetonów. Wskaż hipotezę i zapisaną w mandacie reakcję.',branch,next_result)),
 'prompts',array['Wybierz ID pierwszej próby, która gwarantuje zmieszczenie się w limicie dla każdego wyniku.','Podaj ID drugiej próby dla rzeczywistego wyniku z telemetrii.','Podaj HIPOTEZA|REAKCJA, np. H0|DZIALANIE.'],
 'hints',array['Sprawdź koszt pierwszej próby w najgorszym przypadku.','Jeden wynik binarny nie rozróżni trzech hipotez.','Wyeliminuj hipotezy sprzeczne z wynikiem z pierwszej próby.','Połącz oba wyniki, a reakcję odczytaj z mandatu.'],
 'answers',array[ids[1],branch,token],'review','Najpierw '||ids[1]||' dzieli hipotezy po dwie. Dalsza próba '||branch||' rozdziela wyłącznie pozostałą parę. Wynik: '||token||'.');
end $f$;
revoke all on function agc_ctf_private.crypto_budget(text) from public,anon,authenticated;

create function agc_ctf_private.crypto_blind_repeat(seed text) returns jsonb language plpgsql immutable strict set search_path='' as $case$
declare h bytea:=sha256(convert_to(seed||':blind-policy','UTF8')); b text[]; chips text[]; controls text; replay text; keys text; verdict text; updated text; track int:=get_byte(h,0)%3; chip_key text;
begin
 select array_agg('T'||(20+i) order by md5(seed||':blind:'||i)) into b from generate_series(1,5)i;
 select array_agg('C'||(10+i) order by md5(seed||':controls:'||i)) into chips from generate_series(1,6)i;
 select string_agg(id||';'||val,chr(10) order by id collate "C") into controls from unnest(chips,array['Pełny łańcuch certyfikacji','Produkcyjny zakres wpisu','Dwa różne źródła','Numer raportu','Rozmiar danych','Format eksportu']) x(id,val);
 select string_agg(id,'+' order by id collate "C") into chip_key from unnest(chips[1:3])id;
 select string_agg(row_data,chr(10) order by md5(seed||row_data)) into replay from unnest(array[
  format('%s;PROD;PELNY;AUDYT+ARCHIWUM',b[1]),format('%s;PROD;PRZERWANY;AUDYT+ARCHIWUM',b[2]),format('%s;PROD;PELNY;AUDYT+?',b[3]),format('%s;LAB;PELNY;AUDYT+?',b[4]),format('%s;PROD;PELNY;AUDYT+AUDYT',b[5])]) q(row_data);
 select string_agg(x.id||'='||x.status,',' order by x.id collate "C") into keys from unnest(b,array['PASS','HOLD','UNKNOWN','HOLD','HOLD']) x(id,status);
 updated:=case track when 0 then 'ARCHIWUM' when 1 then 'AUDYT' else '?' end;
 verdict:=(case track when 0 then 'PASS' when 1 then 'HOLD' else 'UNKNOWN' end)||'|'||chips[3];
 return jsonb_build_object('title','CR-010 · Niezależna powtórka','level',8,'category','Cryptography','brief','Zablokuj regułę odbioru przed zobaczeniem danych. Ocena ślepej próbki musi odróżnić potwierdzone naruszenie od braku informacji.',
 'files',jsonb_build_object('00-zasady-proby.txt','Do niezależnego odbioru potrzebujesz zakresu PROD, pełnego łańcucha certyfikacji i dwóch różnych potwierdzonych źródeł. Numer, rozmiar i rodzaj eksportu nie decydują o odbiorze. PASS: wszystkie wymogi potwierdzone. HOLD: przynajmniej jedno naruszenie udowodnione, nawet jeśli inna cecha jest nieznana. UNKNOWN: brak danych i jednocześnie żadnego udowodnionego naruszenia. ? oznacza nieznaną wartość.',
 '01-plan-powtorki.csv','KOD;WARUNEK'||chr(10)||controls,
 '02-slepa-proba.csv','ID;ZAKRES;LANCUCH;ZRODLA'||chr(10)||replay,
 '03-odsloniecie.txt',format('Odsłonięto przypadek %s, który miał źródła AUDYT+?. W niezależnej próbie zakres nadal PROD i łańcuch nadal PELNY; nowe potwierdzenie źródeł: AUDYT+%s. Ponownie zastosuj zablokowaną regułę i podaj kod warunku, którego dowód uzupełniono.',b[3],updated)),
 'prompts',array['Zablokuj dokładnie trzy kody warunków, alfabetycznie, połączone +.','Oceń każdą zakodowaną próbkę: ID=PASS, ID=HOLD lub ID=UNKNOWN. Rozdziel przecinkami, rosnąco po ID.','Podaj PASS|KOD_WARUNKU, HOLD|KOD_WARUNKU albo UNKNOWN|KOD_WARUNKU.'],
 'hints',array['Deklaruj tylko warunki istotne dla decyzji.','Nieznana informacja nie jest automatycznie naruszeniem.','Jawne naruszenie ma pierwszeństwo przed brakiem danych.','Porównuj wyniki przed i po uzupełnieniu tego samego warunku.'],
 'answers',array[chip_key,keys,verdict],
 'review',format('Zadeklarowano tylko zakres, łańcuch i niezależność źródeł. W ślepej powtórce: %s. Po uzupełnieniu źródła niezależna ocena daje %s.',keys,verdict));
end $case$;
revoke all on function agc_ctf_private.crypto_blind_repeat(text) from public,anon,authenticated;

create function agc_ctf_private.crypto_archive_jigsaw(seed text) returns jsonb language plpgsql immutable strict set search_path='' as $case$
declare h bytea:=sha256(convert_to(seed||':cert-jigsaw','UTF8')); hx text:=upper(encode(h,'hex')); ids text[]; edges text[]; hole int:=2+get_byte(h,0)%3; archive text:='ARC-'||substr(hx,1,6); original text:='TAG-'||substr(hx,7,5); accepted boolean:=get_byte(h,1)%2=0; tiles text; idx text; order_key text; verdict text;
begin
 select array_agg('F'||lpad(x::text,2,'0') order by md5(seed||':jigsaw:'||x)) into ids from generate_series(1,7)x;
 edges:=array['START','S1-'||substr(hx,12,3),'S2-'||substr(hx,15,3),'S3-'||substr(hx,18,3),'S4-'||substr(hx,21,3),'KONIEC'];
 select string_agg(row_data,chr(10) order by md5(seed||row_data)) into tiles from (
  select format('%s;%s;%s;%s',ids[x],edges[x],edges[x+1],case when x=hole then 'BRAK' else 'TAG-'||substr(hx,24+5*(x-1),5) end) row_data from generate_series(1,5)x
  union all select format('%s;%s;%s;TAG-%s',ids[6],edges[2],edges[4],substr(hx,50,5))
  union all select format('%s;%s;%s;TAG-%s',ids[7],edges[3],edges[5],substr(hx,55,5))) q;
 select string_agg(row_data,chr(10) order by md5(seed||row_data)) into idx from unnest(array[
  format('%s;%s;%s;%s;INDEKS-1',archive,edges[hole],edges[hole+1],original),
  format('%s;%s;NIEZGODNA;TAG-X3;INDEKS-1',archive,edges[hole]),
  format('%s;NIEZGODNA;%s;TAG-X4;INDEKS-1',archive,edges[hole+1]),
  format('ARC-TEST;%s;%s;TAG-X5;INDEKS-2',edges[hole],edges[hole+1])]) q(row_data);
 order_key:=array_to_string(ids[1:5],'>'); verdict:=case when accepted then 'ARCHIWIZUJ' else 'WSTRZYMAJ' end;
 return jsonb_build_object('title','CR-011 · Brakujący fragment','level',8,'category','Cryptography','brief','Odtwórz syntetyczny odpis certyfikatu z ocalałych fragmentów. Połącz krawędzie, odzyskaj nieczytelne pole z niezależnego indeksu i oceń wiarygodność jego pochodzenia.',
 'files',jsonb_build_object('01-certyfikat-reguly.txt',format('Odtwórz odpis %s. Początek ma lewą krawędź START, koniec ma prawą krawędź KONIEC. Każda prawa krawędź musi być identyczna z lewą następnej płytki. Pełny odpis ma dokładnie pięć płytek. Dwa luźne fragmenty to fałszywe tropy. Wpis BRAK uzupełnij wyłącznie rekordem z tym samym ID odpisu i obiema identycznymi krawędziami. Do archiwizacji wymagany jest potwierdzony odbiór źródła indeksu.',archive),
 '02-certyfikat-puzzle.csv','ID;LEWA;PRAWA;POLE'||chr(10)||tiles,
 '03-certyfikat-indeks.csv','ARCHIWUM;LEWA;PRAWA;POLE;ZRODLO'||chr(10)||idx,
 '04-certyfikat-odbior.txt',format('Niezależna kontrola przekazania INDEKS-1 dla %s: %s. Potwierdzenie oznacza ARCHIWIZUJ, brak potwierdzenia oznacza WSTRZYMAJ. W obu przypadkach zachowaj odzyskaną wartość w uzasadnieniu.',archive,case when accepted then 'POTWIERDZONO' else 'BRAK POTWIERDZENIA' end)),
 'prompts',array['Ułóż odpis od START do KONIEC. Podaj pięć ID w kolejności, oddzielając je znakiem >.','Odzyskaj pole z indeksu. Podaj ID_USZKODZONEJ_PLYTKI|WARTOSC.','Podaj ARCHIWIZUJ|WARTOSC albo WSTRZYMAJ|WARTOSC.'],
 'hints',array['Zacznij od płytki z lewą krawędzią START.','Niektóre pasujące krawędzie tworzą skrót. Nawet przy końcu KONIEC odpis musi mieć pięć płytek.','W indeksie muszą się zgadzać trzy pola: ID odpisu i obie krawędzie.','Pasujący rekord pozwala odtworzyć treść, ale nie zastępuje niezależnego potwierdzenia pochodzenia.'],
 'answers',array[order_key,ids[hole]||'|'||original,verdict||'|'||original],
 'review',format('Spójny odpis to %s. Brak na %s odtwarza rekord indeksu o tej samej parze krawędzi i ID odpisu; wartość to %s. Decyzja: %s.',order_key,ids[hole],original,verdict));
end $case$;
revoke all on function agc_ctf_private.crypto_archive_jigsaw(text) from public,anon,authenticated;

-- Route new variants without changing earlier seeds, missions or scoring.
alter function agc_ctf_private.crypto_manifest(integer,text) rename to crypto_manifest_first_eight;
create function agc_ctf_private.crypto_manifest(m integer,seed text) returns jsonb
language plpgsql immutable strict set search_path='' as $case$
begin
 if m between 1 and 8 then return agc_ctf_private.crypto_manifest_first_eight(m,seed);end if;
 case m
 when 9 then return agc_ctf_private.crypto_budget(seed);
 when 10 then return agc_ctf_private.crypto_blind_repeat(seed);
 when 11 then return agc_ctf_private.crypto_archive_jigsaw(seed);
 else raise exception 'Brak misji';
 end case;
end $case$;
revoke all on function agc_ctf_private.crypto_manifest(integer,text) from public,anon,authenticated;

create function agc_ctf_private.crypto_batch_files(m integer,stage integer,files jsonb) returns jsonb
language sql immutable strict set search_path='' as $fn$
 select case when stage=1 then files - later - last when stage=2 then files - last else files end
 from (select
  (array['03-budzet-telemetria.txt','02-slepa-proba.csv','03-certyfikat-indeks.csv'])[m-8] as later,
  (array['04-budzet-decyzja.txt','03-odsloniecie.txt','04-certyfikat-odbior.txt'])[m-8] as last) paths;
$fn$;
revoke all on function agc_ctf_private.crypto_batch_files(integer,integer,jsonb) from public,anon,authenticated;

alter table agc_ctf_private.bin_progress drop constraint bin_progress_mission_check,add check(mission between 1 and 14);
do $migration$
declare d text;
begin
 d:=pg_get_functiondef('agc_ctf_private.genesis_single_cases()'::regprocedure);
 if strpos(d,'generate_series(1,8)i')=0 then raise exception 'Unexpected single catalog';end if;
 execute replace(d,'generate_series(1,8)i','generate_series(1,11)i');
 d:=pg_get_functiondef('public.genesis_crypto_stage(int,int,text,boolean)'::regprocedure);
 if strpos(d,'not between 4 and 11')=0 or strpos(d,$old$case when p_mission=11 and p.step=0$old$)=0 then raise exception 'Unexpected single grading';end if;
 d:=replace(d,'not between 4 and 11','not between 4 and 14');
 d:=replace(d,$old$case when p_mission=11 and p.step=0$old$,$new$case when p_mission between 12 and 14 then agc_ctf_private.crypto_batch_files(p_mission-3,p.step+1,c->'files') when p_mission=11 and p.step=0$new$);
 execute d;
 d:=pg_get_functiondef('arena2035.catalog()'::regprocedure);
 if strpos(d,$old$Ukryty duplikat","category":"Cryptography","difficulty":8}]'::jsonb$old$)=0 then raise exception 'Unexpected arena catalog';end if;
 execute replace(d,$old$Ukryty duplikat","category":"Cryptography","difficulty":8}]'::jsonb$old$,
  $new$Ukryty duplikat","category":"Cryptography","difficulty":8},{"id":1009,"title":"CR-009 · Ograniczony budżet","category":"Cryptography","difficulty":8},{"id":1010,"title":"CR-010 · Niezależna powtórka","category":"Cryptography","difficulty":8},{"id":1011,"title":"CR-011 · Brakujący fragment","category":"Cryptography","difficulty":8}]'::jsonb$new$);
 d:=pg_get_functiondef('arena2035.case_data(integer,uuid)'::regprocedure);
 if strpos(d,'between 1001 and 1008')=0 then raise exception 'Unexpected arena case bounds';end if;
 execute replace(d,'between 1001 and 1008','between 1001 and 1011');
 d:=pg_get_functiondef('public.agc_arena_match(text,jsonb)'::regprocedure);
 if strpos(d,'between 1001 and 1008')=0 or strpos(d,'m in (1003,1004,1005,1006,1007,1008)')=0 or strpos(d,$old$case when m=1008 and next_stage=1$old$)=0 then raise exception 'Unexpected multiplayer grading';end if;
 d:=replace(replace(d,'between 1001 and 1008','between 1001 and 1011'),'m in (1003,1004,1005,1006,1007,1008)','m between 1003 and 1011');
 d:=replace(d,$old$case when m=1008 and next_stage=1$old$,$new$case when m between 1009 and 1011 then agc_ctf_private.crypto_batch_files(m-1000,next_stage,pack->'files') when m=1008 and next_stage=1$new$);
 execute d;
end $migration$;
