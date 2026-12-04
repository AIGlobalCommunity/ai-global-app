create function agc_ctf_private.crypto_cr017(seed text) returns jsonb
language plpgsql immutable strict set search_path='' as $f$
declare
 h bytea:=sha256(convert_to(seed||':restore-parity','UTF8'));
 ids text[]; fmt text; missing int:=get_byte(h,0)%2; rev int:=42+get_byte(h,1);
 trace text:=upper(substr(encode(h,'hex'),9,8)); payload text[]; left_data bytea:=substring(h from 9 for 8);
 right_data bytea:=substring(h from 17 for 8); parity bytea:=decode('0000000000000000','hex');
 trial int:=get_byte(h,2)%3; i int; inventory text; payload_csv text; answer text;
 domain_ids text[]:=array['N','S','E','W']; failed text;
begin
 for i in 0..7 loop parity:=set_byte(parity,i,get_byte(left_data,i)#get_byte(right_data,i));end loop;
 payload:=array[upper(encode(left_data,'hex')),upper(encode(right_data,'hex')),upper(encode(parity,'hex'))];
 select array_agg('B'||(30+j) order by md5(seed||':blob:'||j)) into ids from generate_series(1,5)t(j);
 select string_agg(line,chr(10) order by line collate "C") into inventory from unnest(array[
 format('%s;D%s;%s;OK;%s',ids[1],1-missing,rev,trace),
 format('%s;P;%s;OK;%s',ids[2],rev,trace),
 format('%s;D%s;%s;OK;%s',ids[3],missing,rev-1,trace),
 format('%s;P;%s;BRAK;%s',ids[4],rev,trace),
 format('%s;D%s;%s;OK;%s',ids[5],missing,rev,trace||'X')]) q(line);
 fmt:=case when ids[1]<ids[2] then ids[1]||'+'||ids[2] else ids[2]||'+'||ids[1] end;
 select string_agg(line,chr(10) order by line collate "C") into payload_csv from unnest(array[
 ids[1]||';'||payload[2-missing],ids[2]||';'||payload[3],
 ids[3]||';'||upper(substr(encode(h,'hex'),41,16)),
 ids[4]||';'||upper(substr(encode(h,'hex'),45,16)),
 ids[5]||';'||upper(substr(encode(h,'hex'),49,16))])q(line);
 failed:=case trial when 0 then domain_ids[3]||'+'||domain_ids[4] when 1 then
  case when get_byte(h,3)%2=0 then domain_ids[1] else domain_ids[2] end
  else domain_ids[1]||'+'||domain_ids[2] end;
 answer:=case trial when 0 then 'BEZPOSREDNIO|N+S' when 1 then case when failed='N' then 'ODTWORZ|E+S' else 'ODTWORZ|E+N' end else 'WSTRZYMAJ' end;
 return jsonb_build_object('title','CR-017 · Próba odtworzenia','level',8,'category','Cryptography',
 'brief','Po awarii magazynu masz jedną część archiwum i parzystość. Odzyskaj brakujące dane, a potem oceń, czy nowy układ kopii wytrzyma kolejną awarię.',
 'files',jsonb_build_object('01-cr017-mandat.txt',format('Archiwum: %s. Obowiązuje rewizja %s i potwierdzenie OK. Zachowało się dokładnie jedno wiarygodne źródło danych oraz niezależny blok parzystości P. P = D0 XOR D1, bajt po bajcie. Do próby nie wolno używać innych rewizji ani poświadczeń. Odpowiedź odtworzenia podaj jako brakująca rola|HEX bez spacji. W niezależnej próbie nie licz kopii z wyłączonych domen. Gdy przetrwały obie różne części, wybierz BEZPOSREDNIO; gdy przetrwała jedna część i P, wybierz ODTWORZ; w przeciwnym razie WSTRZYMAJ. Dwie kopie tego samego fragmentu nie są dwiema częściami. Wskaż dwie użyte domeny, rosnąco; gdy dostępnych jest kilka P, wybierz domenę pierwszą alfabetycznie.',trace,rev),
 '02-cr017-bloki.csv','ID;ROLA;REWIZJA;POKWITOWANIE;ARCHIWUM'||chr(10)||inventory,
 '03-cr017-bajty.csv','ID;HEX'||chr(10)||payload_csv,
 '04-cr017-proba.csv',format(E'AWARIA;%s\nDOMENA;ROLA\nN;D0\nS;D1\nE;P\nW;P',failed)),
 'prompts',array['Wybierz dwa wiarygodne bloki. Podaj rosnące ID połączone +.','Odtwórz brakujący blok i podaj ROLA|HEX (16 znaków HEX).','Podaj BEZPOSREDNIO|DOMENA+DOMENA, ODTWORZ|DOMENA+DOMENA albo WSTRZYMAJ.'],
 'hints',array['Wiek i potwierdzenie bloku są tak samo istotne jak jego rola.','Jedno ID ma właściwą rolę i rewizję, ale dotyczy innego archiwum.','XOR tej samej wartości dwa razy przywraca poprzednią wartość.','Zduplikowana parzystość nie zastąpi obu niedostępnych części danych.'],
 'answers',array[fmt,'D'||missing||'|'||payload[missing+1],answer],
 'review',format('Para %s odtwarza D%s o bajtach %s. Po awarii domen %s właściwe rozstrzygnięcie to %s.',fmt,missing,payload[missing+1],failed,answer));
end $f$;
revoke all on function agc_ctf_private.crypto_cr017(text) from public,anon,authenticated;

create function agc_ctf_private.crypto_tree_hash(v text) returns text
language sql immutable strict set search_path='' as $f$
 select upper(encode(sha256(convert_to(v,'UTF8')),'hex'))
$f$;
revoke all on function agc_ctf_private.crypto_tree_hash(text) from public,anon,authenticated;

create function agc_ctf_private.crypto_cr018(seed text) returns jsonb
language plpgsql immutable strict set search_path='' as $f$
declare
 h bytea:=sha256(convert_to(seed||':receipt-tree','UTF8'));
 target int:=get_byte(h,0)%8; trial int:=get_byte(h,1)%3; clue text:=upper(substr(encode(h,'hex'),5,6));
 rev int:=60+get_byte(h,2); ids text[]; tickets text[]; leaves text[]:='{}'; parents text[]:='{}'; pairs text[]:='{}';
 pos int; sibling int; lev int; receipt text; path text; digest text; root text; published text; caption text;
 leaf_rows text[]:='{}'; proof_rows text[]:='{}'; candidates text[]; leaves_csv text; proof_csv text;
begin
 select array_agg('L'||(50+j) order by md5(seed||':leaf:'||j)) into ids from generate_series(1,8)t(j);
 select array_agg('P'||(70+j) order by md5(seed||':node:'||j)) into candidates from generate_series(1,6)t(j);
 for pos in 0..7 loop
  receipt:=case when pos=target or pos=(target+1)%8 then clue else clue||'-'||pos end;
  leaf_rows:=array_append(leaf_rows,format('%s;%s;%s;%s;%s',ids[pos+1],pos,receipt,
    case when pos=(target+1)%8 then rev-1 else rev end,
    case when pos=(target+2)%8 then 'LAB' else 'PROD' end));
  leaves:=array_append(leaves,agc_ctf_private.crypto_tree_hash(format('L:%s:%s:%s:%s:%s',pos,ids[pos+1],receipt,case when pos=(target+1)%8 then rev-1 else rev end,case when pos=(target+2)%8 then 'LAB' else 'PROD' end)));
 end loop;
 for pos in 0..3 loop parents:=array_append(parents,agc_ctf_private.crypto_tree_hash('N:'||leaves[pos*2+1]||':'||leaves[pos*2+2]));end loop;
 for pos in 0..1 loop pairs:=array_append(pairs,agc_ctf_private.crypto_tree_hash('N:'||parents[pos*2+1]||':'||parents[pos*2+2]));end loop;
 root:=agc_ctf_private.crypto_tree_hash('N:'||pairs[1]||':'||pairs[2]);
 pos:=target;
 for lev in 0..2 loop
  sibling:=pos#1;
  digest:=case lev when 0 then leaves[sibling+1] when 1 then parents[sibling+1] else pairs[sibling+1] end;
  proof_rows:=array_append(proof_rows,format('%s;%s;%s;%s',candidates[lev*2+1],lev,sibling,digest));
  proof_rows:=array_append(proof_rows,format('%s;%s;%s;%s',candidates[lev*2+2],lev,pos,
    case lev when 0 then leaves[pos+1] when 1 then parents[pos+1] else pairs[pos+1] end));
  pos:=pos/2;
 end loop;
 path:=candidates[1]||'>'||candidates[3]||'>'||candidates[5];
 select string_agg(line,chr(10) order by line collate "C") into leaves_csv from unnest(leaf_rows) q(line);
 select string_agg(line,chr(10) order by line collate "C") into proof_csv from unnest(proof_rows) q(line);
 published:=case trial when 1 then agc_ctf_private.crypto_tree_hash('independent-case:'||root) else root end;
 caption:=case trial when 0 then 'POTWIERDZ' when 1 then 'ODRZUC_KORZEN' else 'WSTRZYMAJ_PODPIS' end;
 return jsonb_build_object('title','CR-018 · Dowód w drzewie','level',8,'category','Cryptography',
 'brief','W archiwum poświadczeń jest osiem wpisów. Zbuduj dowód obecności wskazanego wpisu bez ujawniania pozostałych rekordów i sprawdź niezależny komunikat o korzeniu.',
 'files',jsonb_build_object('01-cr018-zlecenie.txt',format('Szukany identyfikator wpisu: %s. Zlecenie dotyczy rewizji %s i zakresu PROD. Indeksy są od zera. Dla każdej warstwy sąsiad indeksu parzystego to indeks +1 po prawej, a nieparzystego to indeks −1 po lewej. Przed kolejną warstwą podziel bieżący indeks przez 2, zaokrąglając w dół. SHA-256 licz z tekstu UTF-8. Liść: L:INDEKS:ID:WPIS:REWIZJA:ZAKRES. Rodzic: N:HEX_LEWY:HEX_PRAWY, skróty wielkimi literami. W końcowej ocenie brak ważnego podpisu biuletynu oznacza WSTRZYMAJ_PODPIS; przy podpisie OK niezgodność oznacza ODRZUC_KORZEN. Jedynie ważny podpis wraz ze zgodnym korzeniem pozwala POTWIERDZ.',clue,rev),
 '02-cr018-indeks.csv','ID;INDEKS;WPIS;REWIZJA;ZAKRES'||chr(10)||leaves_csv,
 '03-cr018-dowody.csv','ID;WARSTWA;INDEKS;SKROT'||chr(10)||proof_csv,
 '04-cr018-biuletyn.csv',format(E'PODPIS;KORZEN\n%s;%s',case when trial=2 then 'BRAK' else 'OK' end,published)),
 'prompts',array['Wskaż ID właściwego liścia.', 'Złóż ścieżkę sąsiadów: ID od warstwy 0 do 2 połącz znakiem >.', 'Po porównaniu podaj POTWIERDZ, ODRZUC_KORZEN lub WSTRZYMAJ_PODPIS.'],
 'hints',array['Sam identyfikator wpisu może wystąpić dla innych rewizji.', 'Indeks w tabeli to indeks pozycji, a nie numer w nazwie liścia.', 'Po każdym łączeniu przechodzisz do indeksu rodzica. Lewy skrót zawsze pierwszy.', 'Zgodny korzeń bez ważnego podpisu biuletynu nie wystarcza.'],
 'answers',array[ids[target+1],path,caption],
 'review',format('Liść %s na pozycji %s prowadzi przez %s do korzenia %s. Niezależny biuletyn: %s.',ids[target+1],target,path,root,caption));
end $f$;
revoke all on function agc_ctf_private.crypto_cr018(text) from public,anon,authenticated;

CREATE OR REPLACE FUNCTION agc_ctf_private.crypto_manifest(m integer, seed text)
 RETURNS jsonb
 LANGUAGE plpgsql
 IMMUTABLE STRICT
 SET search_path TO ''
AS $function$
begin
 if m between 1 and 11 then return agc_ctf_private.crypto_manifest_first_eleven(m,seed);end if;
 case m
 when 12 then return agc_ctf_private.crypto_cr012(seed);
 when 13 then return agc_ctf_private.crypto_cr013(seed);
 when 14 then return agc_ctf_private.crypto_cr014(seed);
 when 15 then return agc_ctf_private.crypto_cr015(seed);
 when 16 then return agc_ctf_private.crypto_cr016(seed);
 when 17 then return agc_ctf_private.crypto_cr017(seed);
 when 18 then return agc_ctf_private.crypto_cr018(seed);
 else raise exception 'Brak misji';
 end case;
end $function$
;

CREATE OR REPLACE FUNCTION agc_ctf_private.crypto_batch_files(m integer, stage integer, files jsonb)
 RETURNS jsonb
 LANGUAGE sql
 IMMUTABLE STRICT
 SET search_path TO ''
AS $function$
 select case when stage=1 then files - later - last when stage=2 then files - last else files end
 from (select
  (array['03-budzet-telemetria.txt','02-slepa-proba.csv','03-certyfikat-indeks.csv','03-cr012-zrodla.csv','03-triage-wlasciciele.csv','03-odbior-ruch.csv','03-cr015-kalibracja.csv','03-cr016-operacje.csv','03-cr017-bajty.csv','03-cr018-dowody.csv'])[m-8] as later,
  (array['04-budzet-decyzja.txt','03-odsloniecie.txt','04-certyfikat-odbior.txt','04-cr012-odbior.txt','04-triage-decyzja.txt','04-odbior-proba.txt','04-cr015-termin.txt','04-cr016-kontrola.csv','04-cr017-proba.csv','04-cr018-biuletyn.csv'])[m-8] as last) paths;
$function$
;


alter table agc_ctf_private.bin_progress drop constraint bin_progress_mission_check,
 add constraint bin_progress_mission_check check(mission between 1 and 21);

do $migration$
declare d text;
begin
 d:=pg_get_functiondef('agc_ctf_private.genesis_single_cases()'::regprocedure);
 if strpos(d,'generate_series(1,16)i')=0 then raise exception 'Unexpected single catalog';end if;
 execute replace(d,'generate_series(1,16)i','generate_series(1,18)i');
 d:=pg_get_functiondef('agc_ctf_private.genesis_crypto_stage(int,int,text,boolean)'::regprocedure);
 if strpos(d,'not between 4 and 19')=0 or strpos(d,'p_mission between 12 and 19')=0 then raise exception 'Unexpected single grading';end if;
 execute replace(replace(d,'not between 4 and 19','not between 4 and 21'),'p_mission between 12 and 19','p_mission between 12 and 21');
 d:=pg_get_functiondef('arena2035.catalog()'::regprocedure);
 if strpos(d,$old$Minimalny zakres","category":"Cryptography","difficulty":8}]'::jsonb$old$)=0 then raise exception 'Unexpected arena catalog';end if;
 execute replace(d,$old$Minimalny zakres","category":"Cryptography","difficulty":8}]'::jsonb$old$,
  $new$Minimalny zakres","category":"Cryptography","difficulty":8},{"id":1017,"title":"CR-017 · Próba odtworzenia","category":"Cryptography","difficulty":8},{"id":1018,"title":"CR-018 · Dowód w drzewie","category":"Cryptography","difficulty":8}]'::jsonb$new$);
 d:=pg_get_functiondef('arena2035.case_data(integer,uuid)'::regprocedure);
 if strpos(d,'between 1001 and 1016')=0 then raise exception 'Unexpected arena case bounds';end if;
 execute replace(d,'between 1001 and 1016','between 1001 and 1018');
 d:=pg_get_functiondef('public.agc_arena_match(text,jsonb)'::regprocedure);
 if strpos(d,'between 1001 and 1016')=0 or strpos(d,'m between 1003 and 1016')=0 or strpos(d,'m between 1009 and 1016')=0 then raise exception 'Unexpected multiplayer grading';end if;
 execute replace(replace(replace(d,'between 1001 and 1016','between 1001 and 1018'),'m between 1003 and 1016','m between 1003 and 1018'),'m between 1009 and 1016','m between 1009 and 1018');
end $migration$;
