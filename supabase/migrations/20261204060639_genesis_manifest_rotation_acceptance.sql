alter function agc_ctf_private.crypto_manifest(int,text) rename to crypto_manifest_first_pair;
create function agc_ctf_private.crypto_manifest(m int,seed text) returns jsonb language plpgsql immutable strict set search_path='' as $$
declare h bytea:=sha256(convert_to(seed||':manifest-audit:'||m,'UTF8')); id text[]; t int:=2400+get_byte(h,0); lag int:=3+get_byte(h,1)%12;
 good boolean:=get_byte(h,2)%2=0; payload text:='build='||substr(encode(h,'hex'),1,8)||chr(10)||'channel=release'||chr(10);
 dig text:=encode(sha256(convert_to(payload,'UTF8')),'hex'); alt text:=encode(sha256(convert_to(trim(trailing chr(10) from payload),'UTF8')),'hex');
 docs jsonb; title text; brief text; questions text[]; answers text[]; hints text[]; review text; events text; trials text;
begin
 if m in(1,2) then return agc_ctf_private.crypto_manifest_first_pair(m,seed);end if;
 select array_agg('X'||n order by md5(seed||n)) into id from generate_series(1,9)n;
 if m=3 then
 title:='CR-003 · Alarm po rotacji';
 brief:='SOC wykrył użycie wycofanego klucza. Odtwórz chwilę podpisu, dopasuj skrót bajtów i granice wyjątku. Zamknięcie alarmu wymaga także dowodu kompletności niezależnego archiwum.';
 docs:=jsonb_build_object('01-polityka.txt',format('Klucz OLD może podpisać tylko PROD i dokładny payload.txt w oknie UTC [%s,%s). Rejestr bramy spieszy się o %s sekund. Czas odbioru alarmu nie jest czasem podpisu. Zamknięcie wymaga potwierdzenia jego wpisu w podpisanym zakresie archiwum.',t-10,t,lag));
 select string_agg(x,chr(10) order by md5(seed||x)) into events from unnest(array[
 format('%s OLD PROD %s %s',id[1],t-1+lag,dig),format('%s OLD PROD %s %s',id[2],t+lag,dig),
 format('%s OLD PROD %s %s',id[3],t-1+lag,alt),format('%s OLD QA %s %s',id[4],t-2+lag,dig)])x;
 docs:=docs||jsonb_build_object('02-brama.txt','ID / klucz / zakres / sekunda bramy / SHA256 (podpisy zweryfikowane)'||chr(10)||events,
 '03-archiwum.txt',format('Numer kolejny: %s=%s; %s=%s. Alarm odebrano UTC %s. Niezależny podpisany checkpoint potwierdza wpisy 1..%s włącznie.',id[1],t+4,id[2],t+5,t+7,t+case when good then 4 else 3 end));
 answers:=array[id[1],(t-1)||'|'||(t+4),case when good then 'ZAMKNIJ' else 'UZUPELNIJ' end];
 questions:=array['Który wpis spełnia warunki wyjątku dla podpisu? Podaj ID.','Podaj UTC_PODPISU|NUMER_W_ARCHIWUM dla tego wpisu.','ZAMKNIJ alarm tego wpisu albo UZUPELNIJ dowód archiwalny.'];
 hints:=array['Zachowaj końcowy LF podczas obliczania skrótu.','Odejmij przesunięcie bramy.','Prawa granica okna jest wyłączna.','Porównaj numer wpisu z ostatnim potwierdzonym numerem.'];
 review:='Dopasowanie skrótu bez końcowego LF wskazuje inny artefakt. Sam uprawniony podpis nie wystarcza: checkpoint musi obejmować jego numer, niezależnie od chwili dostarczenia alarmu.';
 elsif m=4 then
 title:='CR-004 · Próba dwóch weryfikatorów';
 brief:='Przed wydaniem modułu zbuduj parę kontrolną, która izoluje sprawdzanie zakresu podpisu. Z wyników dwóch silników wybierz właściwy, a następnie rozstrzygnij niezależną próbę po restarcie.';
 select string_agg(x,chr(10) order by md5(seed||x)) into trials from unnest(array[
 format('%s VALID PROD %s',id[1],dig),format('%s VALID TEST %s',id[2],dig),
 format('%s INVALID TEST %s',id[3],dig),format('%s VALID TEST %s',id[4],alt)])x;
 docs:=jsonb_build_object('01-protokol.txt','Wymagany wynik ACCEPT wyłącznie dla poprawnego podpisu, zakresu PROD i dokładnego SHA256 payload.txt. Próba ujemna ma zmieniać tylko zakres. Odbiór wymaga, aby wybrany silnik nadal odrzucał tę próbę po restarcie.',
 '02-proby.txt','ID / stan podpisu / zakres / SHA256'||chr(10)||trials,
 '03-pomiary.txt',format(E'Próba | silnik %s | silnik %s\n%s ACCEPT ACCEPT\n%s ACCEPT REJECT\n%s REJECT REJECT\n%s REJECT REJECT\nPo restarcie: silnik %s, próba %s, wynik %s.',id[5],id[6],id[1],id[2],id[3],id[4],id[6],id[2],case when good then 'REJECT' else 'ACCEPT' end));
 answers:=array[id[1]||'|'||id[2],id[6]||'|'||id[5],case when good then 'ODBIERZ' else 'WSTRZYMAJ' end];
 questions:=array['Zaprojektuj parę dodatnia|ujemna, zmieniając wyłącznie zakres. Podaj oba ID.','Podaj SILNIK_ZGODNY|SILNIK_POMIJAJĄCY_ZAKRES przed restartem.','Po restarcie: ODBIERZ albo WSTRZYMAJ wydanie wybranego silnika.'];
 hints:=array['Policz skrót dokładnych bajtów.','Porównaj wszystkie trzy właściwości prób.','Sprawdź, który silnik rozróżnia parę kontrolną.','Zweryfikuj zachowanie po restarcie na tej samej próbie.'];
 review:='Próba zmieniająca podpis i zakres jednocześnie nie potwierdza kontroli zakresu. Porównanie pojedynczej różnicy ujawnia błąd, a niezależna powtórka sprawdza trwałość wyniku.';
 else raise exception 'Brak misji';end if;
 return jsonb_build_object('title',title,'level',8,'category','Cryptography','brief',brief,'files',docs||jsonb_build_object('payload.txt',payload),'answers',answers,'prompts',questions,'hints',hints,'review',review||' Wynik tej instancji: '||array_to_string(answers,' → '));
end $$;
revoke all on function agc_ctf_private.crypto_manifest(int,text) from public,anon,authenticated;
alter table agc_ctf_private.bin_progress drop constraint bin_progress_mission_check,add check(mission between 1 and 7);
do $$ declare d text;begin
 d:=pg_get_functiondef('agc_ctf_private.genesis_single_cases()'::regprocedure);execute replace(d,'generate_series(1,2)i','generate_series(1,4)i');
 d:=pg_get_functiondef('public.genesis_crypto_stage(int,int,text,boolean)'::regprocedure);execute replace(d,'not in(4,5)','not between 4 and 7');
 d:=pg_get_functiondef('arena2035.catalog()'::regprocedure);execute replace(d,'}]''::jsonb','},{"id":1003,"title":"CR-003 · Alarm po rotacji","category":"Cryptography","difficulty":8},{"id":1004,"title":"CR-004 · Próba dwóch weryfikatorów","category":"Cryptography","difficulty":8}]''::jsonb');
 d:=pg_get_functiondef('arena2035.case_data(integer,uuid)'::regprocedure);execute replace(d,'in(1001,1002)','between 1001 and 1004');
 d:=pg_get_functiondef('public.agc_arena_match(text,jsonb)'::regprocedure);execute replace(d,'in(1001,1002)','between 1001 and 1004');
end $$;
