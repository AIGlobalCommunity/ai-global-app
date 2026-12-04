create function agc_ctf_private.crypto_cr015(seed text) returns jsonb
language plpgsql immutable strict set search_path='' as $f$
declare
 h bytea:=sha256(convert_to(seed||':signed-witness','UTF8'));
 trace text:=upper(substr(encode(h,'hex'),1,8));
 ids text[]; base int:=240+get_byte(h,0); width int:=3+get_byte(h,1)%8;
 offsets int[]:=array[2+get_byte(h,2)%17,-3-get_byte(h,3)%18,4+get_byte(h,4)%12];
 quorum text; rows text; shifts text; win int; trial int:=get_byte(h,5)%3; verdict text;
begin
 select array_agg('W'||(10+i) order by md5(seed||':witness:'||i)) into ids from generate_series(1,6)i;
 select string_agg(line,chr(10) order by line collate "C") into rows from unnest(array[
 format('%s;A;7;OK;%s;%s;%s',ids[1],trace,base-6+offsets[1],base+width+offsets[1]),
 format('%s;B;7;OK;%s;%s;%s',ids[2],trace,base+offsets[2],base+width+5+offsets[2]),
 format('%s;C;7;OK;%s;%s;%s',ids[3],trace,base-2+offsets[3],base+width+2+offsets[3]),
 format('%s;A;6;OK;%s;%s;%s',ids[4],trace,base-10,base+width+3),
 format('%s;B;7;BLAD;%s;%s;%s',ids[5],trace,base-11,base+width),
 format('%s;C;7;OK;%s;%s;%s',ids[6],trace||'X',base+3,base+width+5)]) t(line);
 select string_agg(w,'+' order by w collate "C") into quorum from unnest(ids[1:3]) t(w);
 shifts:=format(E'DOMENA;LOKALNY_MINUS_WSPOLNY\nA;%s\nB;%s\nC;%s',offsets[1],offsets[2],offsets[3]);
 win:=case trial when 0 then base+width when 1 then base-1 else base+width-1 end;
 verdict:=case trial when 0 then 'DO_CZASU' when 1 then 'PO_TERMINIE' else 'NIEROZSTRZYGNIETE' end;
 return jsonb_build_object('title','CR-015 · Przesunięty zegar','level',8,'category','Cryptography',
 'brief','Spór o to, czy podpis dotarł przed zamknięciem archiwum. Złóż niezależne poświadczenia w przedział czasu. Nawet przy ważnych podpisach werdykt może pozostać niepewny.',
 'files',jsonb_build_object('01-cr015-mandat.txt','Identyfikator badanego zdarzenia: '||trace||'. Obowiązuje rewizja 7 i podpis OK. Dobierz po jednym poświadczeniu z domen A, B i C dla tego samego zdarzenia. Przedziały są domknięte. Surowe liczby są w sekundach lokalnych, nie porównuj ich między domenami przed kalibracją. Odejmij podpisane przesunięcie (lokalny minus wspólny) od obu granic. Najwcześniejszy możliwy czas to maksimum początków, najpóźniejszy to minimum końców. Termin jest włącznie: DO_CZASU, jeśli cały przedział nie przekracza terminu; PO_TERMINIE, jeśli cały przedział jest późniejszy; w przeciwnym razie NIEROZSTRZYGNIETE.',
 '02-cr015-swiadkowie.csv','ID;DOMENA;REWIZJA;PODPIS;ZDARZENIE;OD;DO'||chr(10)||rows,
 '03-cr015-kalibracja.csv',shifts,
 '04-cr015-termin.txt',format('Niezależna kontrola: zatwierdzony termin dostarczenia podpisu (włącznie) na wspólnej osi: %s s. Ważność podpisów nie rozstrzyga czasu dostarczenia.',win)),
 'prompts',array['Wybierz po jednym wiarygodnym poświadczeniu z każdej domeny. Podaj ID rosnąco połączone +.','Podaj część wspólną przedziałów po kalibracji jako OD|DO (sekundy).','Wydaj werdykt: DO_CZASU, PO_TERMINIE lub NIEROZSTRZYGNIETE.'],
 'hints',array['Wybór zależy od zdarzenia, rewizji, podpisu i niezależności, nie od surowych sekund.','Jedno poświadczenie ma właściwą domenę, lecz inną końcówkę identyfikatora zdarzenia.','Odejmowanie ujemnego przesunięcia przesuwa oba końce do przodu.','Termin równy prawej granicy nadal pozwala stwierdzić DO_CZASU.'],
 'answers',array[quorum,base||'|'||(base+width),verdict],
 'review',format('Quorum %s daje wspólny przedział [%s, %s]. Termin %s s oznacza %s.',quorum,base,base+width,win,verdict));
end $f$;
revoke all on function agc_ctf_private.crypto_cr015(text) from public,anon,authenticated;
create function agc_ctf_private.crypto_scope_plan(ids text[], costs int[], masks int[], budget int, embargo int) returns text
language sql immutable strict set search_path='' as $f$
 select coalesce((select actions from (
 select p, string_agg(ids[i],'+' order by ids[i] collate "C") actions, sum(costs[i]) cost, count(*) steps
 from generate_series(1,127) t(p) cross join generate_series(1,7) j(i)
 where (p & (1<<(i-1)))>0 and (p & embargo)=0
 group by p having bit_or(masks[i])=15 and sum(costs[i])<=budget
 ) candidates order by cost,steps,actions collate "C" limit 1),'WSTRZYMAJ')
$f$;
revoke all on function agc_ctf_private.crypto_scope_plan(text[],int[],int[],int,int) from public,anon,authenticated;
create function agc_ctf_private.crypto_cr016(seed text) returns jsonb
language plpgsql immutable strict set search_path='' as $f$
declare
 h bytea:=sha256(convert_to(seed||':scope-control','UTF8'));
 fp text:=upper(substr(encode(h,'hex'),1,12)); good text:=upper(substr(encode(h,'hex'),13,12));
 services text[]; ids text[]; target text; assets text; cmds text;
 masks int[]:=array[3,12,5,10,15,31,8];
 cost int[]:=array[2+get_byte(h,0)%2,4,3,5,12,1,2];
 trial int:=get_byte(h,1)%3; budget int; embargo int; base_plan text; final_plan text;
begin
 select array_agg('S'||(20+i) order by md5(seed||':service:'||i)) into services from generate_series(1,7)i;
 select array_agg('K'||(40+i) order by md5(seed||':change:'||i)) into ids from generate_series(1,7)i;
 select string_agg(s,'+' order by s collate "C") into target from unnest(services[1:4]) t(s);
 select string_agg(line,chr(10) order by line collate "C") into assets from unnest(array[
  format('%s;PROD;OK;%s',services[1],fp),format('%s;PROD;OK;%s',services[2],fp),
  format('%s;PROD;OK;%s',services[3],fp),format('%s;PROD;OK;%s',services[4],fp),
  format('%s;PROD;OK;%s',services[5],good),format('%s;LAB;OK;%s',services[6],fp),
  format('%s;PROD;BRAK;%s',services[7],fp)]) t(line);
 select string_agg(format('%s;%s;%s',ids[i],cost[i],(
   select string_agg(services[s],'+' order by services[s] collate "C") from generate_series(1,5) q(s) where (masks[i] & (1<<(s-1)))>0
 )),chr(10) order by ids[i] collate "C") into cmds from generate_series(1,7) t(i);
 base_plan:=agc_ctf_private.crypto_scope_plan(ids,cost,masks,15,0);
 budget:=case when trial=2 then 6 else 15 end;
 embargo:=case when trial=0 then 0 else 2 end;
 final_plan:=agc_ctf_private.crypto_scope_plan(ids,cost,masks,budget,embargo);
 return jsonb_build_object('title','CR-016 · Minimalny zakres','level',8,'category','Cryptography',
 'brief','Jeden odcisk certyfikatu uruchamia akcję awaryjną. Zasymuluj unieważnienie tylko tam, gdzie jest potrzebne, ogranicz koszt przestoju i przelicz plan po niezależnej kontroli.',
 'files',jsonb_build_object('01-cr016-mandat.txt','Odcisk wycofywanego certyfikatu: '||fp||'. Zmieniaj wyłącznie potwierdzone pozycje PROD (poświadczenie OK) o dokładnie tym odcisku. Pakiet operacji ma objąć wszystkie takie usługi i żadnej innej. Liczy się suma kosztów operacji, także przy nakładających się zakresach. Limit początkowy: 15. Wygrywa najmniejszy koszt, potem najmniej operacji, potem pierwszy alfabetycznie ciąg rosnących ID. To symulacja, żadna operacja nie zostanie wykonana.',
 '02-cr016-inwentarz.csv','ID;ZAKRES;POSWIADCZENIE;ODCISK'||chr(10)||assets,
 '03-cr016-operacje.csv','ID;KOSZT;USLUGI'||chr(10)||cmds,
 '04-cr016-kontrola.csv',format(E'LIMIT;BLOKADA\n%s;%s',budget,case when embargo=0 then 'BRAK' else ids[2] end)),
 'prompts',array['Wybierz wszystkie potwierdzone usługi, które wymagają zmiany. Podaj rosnące ID połączone +.','Złóż najtańszy zgodny pakiet operacji. Podaj rosnące ID połączone +.','Zastosuj nowy limit i blokadę z kontroli. Podaj rosnące ID nowego optymalnego pakietu połączone + lub WSTRZYMAJ.'],
 'hints',array['Odcisk to nie wszystko: LAB oraz niepotwierdzony zapis nie dają mandatu.','Chronionej usługi nie wolno wyłączyć dla oszczędności.','Koszt licz za każdą operację. Dwa pokrywające się zakresy nie obniżają sumy kosztów.','Po kontroli zakres uprawnień jest ten sam, zmieniają się tylko limit i dostępność operacji.'],
 'answers',array[target,base_plan,final_plan],
 'review',format('Uprawniony zakres %s. Początkowy plan: %s. Po niezależnej kontroli: %s.',target,base_plan,final_plan));
end $f$;
revoke all on function agc_ctf_private.crypto_cr016(text) from public,anon,authenticated;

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
  (array['03-budzet-telemetria.txt','02-slepa-proba.csv','03-certyfikat-indeks.csv','03-cr012-zrodla.csv','03-triage-wlasciciele.csv','03-odbior-ruch.csv','03-cr015-kalibracja.csv','03-cr016-operacje.csv'])[m-8] as later,
  (array['04-budzet-decyzja.txt','03-odsloniecie.txt','04-certyfikat-odbior.txt','04-cr012-odbior.txt','04-triage-decyzja.txt','04-odbior-proba.txt','04-cr015-termin.txt','04-cr016-kontrola.csv'])[m-8] as last) paths;
$function$
;


alter table agc_ctf_private.bin_progress drop constraint bin_progress_mission_check,
 add constraint bin_progress_mission_check check(mission between 1 and 19);

do $migration$
declare d text;
begin
 d:=pg_get_functiondef('agc_ctf_private.genesis_single_cases()'::regprocedure);
 if strpos(d,'generate_series(1,14)i')=0 then raise exception 'Unexpected single catalog';end if;
 execute replace(d,'generate_series(1,14)i','generate_series(1,16)i');
 d:=pg_get_functiondef('agc_ctf_private.genesis_crypto_stage(int,int,text,boolean)'::regprocedure);
 if strpos(d,'not between 4 and 17')=0 or strpos(d,'p_mission between 12 and 17')=0 then raise exception 'Unexpected single grading';end if;
 execute replace(replace(d,'not between 4 and 17','not between 4 and 19'),'p_mission between 12 and 17','p_mission between 12 and 19');
 d:=pg_get_functiondef('arena2035.catalog()'::regprocedure);
 if strpos(d,$old$Próba odbiorowa","category":"Cryptography","difficulty":8}]'::jsonb$old$)=0 then raise exception 'Unexpected arena catalog';end if;
 execute replace(d,$old$Próba odbiorowa","category":"Cryptography","difficulty":8}]'::jsonb$old$,
  $new$Próba odbiorowa","category":"Cryptography","difficulty":8},{"id":1015,"title":"CR-015 · Przesunięty zegar","category":"Cryptography","difficulty":8},{"id":1016,"title":"CR-016 · Minimalny zakres","category":"Cryptography","difficulty":8}]'::jsonb$new$);
 d:=pg_get_functiondef('arena2035.case_data(integer,uuid)'::regprocedure);
 if strpos(d,'between 1001 and 1014')=0 then raise exception 'Unexpected arena case bounds';end if;
 execute replace(d,'between 1001 and 1014','between 1001 and 1016');
 d:=pg_get_functiondef('public.agc_arena_match(text,jsonb)'::regprocedure);
 if strpos(d,'between 1001 and 1014')=0 or strpos(d,'m between 1003 and 1014')=0 or strpos(d,'m between 1009 and 1014')=0 then raise exception 'Unexpected multiplayer grading';end if;
 execute replace(replace(replace(d,'between 1001 and 1014','between 1001 and 1016'),'m between 1003 and 1014','m between 1003 and 1016'),'m between 1009 and 1014','m between 1009 and 1016');
end $migration$;
