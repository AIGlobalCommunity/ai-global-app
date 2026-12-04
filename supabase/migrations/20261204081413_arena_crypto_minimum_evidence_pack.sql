-- CR-006: minimum disclosure in a closed, synthetic cryptographic evidence inventory.
alter function agc_ctf_private.crypto_manifest(integer,text) rename to crypto_manifest_first_five;

create function agc_ctf_private.crypto_manifest(m integer,seed text) returns jsonb
language plpgsql immutable strict set search_path='' as $case$
declare
 h bytea:=sha256(convert_to(seed||':evidence-pack:'||m,'UTF8'));
 ids text[]; withdraw_idx int:=1+get_byte(h,0)%2; delta int:=get_byte(h,1)%3;
 gaps int:=get_byte(h,2)%2; budget int;
 labels text[]:=array['MONITOR','AUDYT','LAB','WERYFIKACJA','KONTROLA','DEPOT','OPERACJE','BADANIA','ARCHIWUM'];
 bits int[]:=array[3,12,5,10,9,6,4,15,15];
 words text[]:=array['P+S','U+C','P+U','S+C','P+C','S+U','U','P+S+U+C','P+S+U+C'];
 costs int[]:=array[2,3,3,3,4,3,4,1,1];
 vis text[]:=array['PUBLICZNY','PUBLICZNY','PUBLICZNY','PUBLICZNY','PUBLICZNY','PUBLICZNY','PUBLICZNY','WEWNETRZNY','PUBLICZNY'];
 seals text[]:=array['OK','OK','OK','OK','OK','OK','OK','OK','NIEWAZNA'];
 count_docs int; total int; covered int; p_sources int; u_sources int; chosen text[]; docset text; inventory text;
 stage_no int; mask int; i int; best_cost int; best_count int; ties int; best_ids text;
 answers text[]:=array[]::text[]; route text;
begin
 if m between 1 and 5 then return agc_ctf_private.crypto_manifest_first_five(m,seed);end if;
 if m<>6 then raise exception 'Brak misji';end if;
 select array_agg('E'||lpad(n::text,2,'0') order by md5(seed||n)) into ids from generate_series(1,9)n;
 for stage_no in 1..2 loop
  best_cost:=2147483647;best_count:=2147483647;ties:=0;best_ids:=null;
  for mask in 1..511 loop
   if (mask & 384)<>0 or (stage_no=2 and (mask & (1<<(withdraw_idx-1)))<>0) then continue;end if;
   chosen:=array[]::text[];count_docs:=0;total:=0;covered:=0;p_sources:=0;u_sources:=0;
   for i in 1..7 loop
    if (mask & (1<<(i-1)))=0 then continue;end if;
    chosen:=array_append(chosen,ids[i]);count_docs:=count_docs+1;total:=total+costs[i]+delta;covered:=covered|bits[i];
    if (bits[i]&1)<>0 then p_sources:=p_sources|(1<<(i-1));end if;
    if (bits[i]&4)<>0 then u_sources:=u_sources|(1<<(i-1));end if;
   end loop;
   -- Each card has one distinct issuer. P and U must admit a pair of different issuers.
   if covered<>15 or (p_sources|u_sources) in (1,2,4,8,16,32,64) then continue;end if;
   if (total,count_docs)<(best_cost,best_count) then
    select string_agg(v,'+' order by v collate "C") into best_ids from unnest(chosen)v;
    best_cost:=total;best_count:=count_docs;ties:=1;
   elsif (total,count_docs)=(best_cost,best_count) then ties:=ties+1;end if;
  end loop;
  if ties<>1 then raise exception 'Niejednoznaczny minimalny pakiet';end if;
  answers:=array_append(answers,best_ids);
 end loop;
 budget:=best_cost-gaps;
 route:=case when gaps=0 then 'PRZEKAZ|'||best_cost else 'WSTRZYMAJ|'||gaps end;
 answers:=array_append(answers,route);
 select string_agg(format('%s;%s;%s;%s;%s;%s',ids[n],labels[n],words[n],costs[n]+delta,vis[n],seals[n]),chr(10) order by ids[n] collate "C") into inventory from generate_series(1,9)n;
 return jsonb_build_object('title','CR-006 · Pakiet minimalny','level',8,'category','Cryptography',
 'brief','Zewnętrzny audytor ma potwierdzić autentyczność wydania bez przejmowania danych wewnętrznych. Złóż najtańszy pakiet niezależnych dowodów, a potem odbuduj go po wycofaniu jednego dokumentu.',
 'files',jsonb_build_object(
  '01-reguly.txt','Wymagane: P (pochodzenie wydania), S (zgodność skrótu), U (upoważnienie do podpisu), C (ciągłość rejestru). Udostępniaj tylko karty PUBLICZNY z ważną pieczęcią OK. P i U muszą dać się potwierdzić dowodami od różnych wystawców. Minimalizuj najpierw koszt ujawnienia, potem liczbę kart. Identyfikatory podawaj rosnąco, rozdzielone znakiem +.',
  '02-karty-pakietu.csv','ID;WYSTAWCA;POKRYCIE;KOSZT;DOSTEP;PIECZEC'||chr(10)||inventory,
  '03-zmiana.txt',format('Od etapu 2 audytor nie ma dostępu do %s. W etapie 3 porównaj koszt poprawionego pakietu z limitem %s. Jeśli się mieści, podaj PRZEKAZ|KOSZT. Jeśli nie, podaj WSTRZYMAJ|BRAKUJACY_LIMIT. Nie wysyłaj częściowego dowodu.',ids[withdraw_idx],budget)),
 'prompts',array['Zbuduj pakiet początkowy o minimalnym koszcie. Podaj rosnące ID połączone znakiem +.','Zmień pakiet po wycofaniu dowodu. Podaj rosnące ID nowego minimum połączone znakiem +.','Zastosuj limit odbiorcy: PRZEKAZ|KOSZT lub WSTRZYMAJ|BRAKUJACY_LIMIT.'],
 'hints',array['Odrzuć kartę wewnętrzną i kartę bez ważnej pieczęci, nawet jeśli wyglądają tanio.','Pełne pokrycie nie wystarcza: przynajmniej jedna para dowodów P i U musi pochodzić od dwóch różnych wystawców.','Po wycofaniu karty policz minimum od nowa, zamiast wymieniać jeden dokument na podobny.','Porównuj limit z kosztem poprawionego pakietu, a nie pierwszego rozwiązania.'],
 'answers',answers,'review','Minimalizacja ogranicza informacje, które otrzyma audytor, nie osłabiając jego decyzji. Odczytaj ważność i zakres dostępu, potwierdź wszystkie cztery twierdzenia, a na końcu sprawdź niezależność źródeł oraz limit. Wynik tej instancji: '||array_to_string(answers,' → '));
end $case$;

revoke all on function agc_ctf_private.crypto_manifest(integer,text) from public,anon,authenticated;
alter table agc_ctf_private.bin_progress drop constraint bin_progress_mission_check,add check(mission between 1 and 9);

do $migration$
declare d text;
begin
 d:=pg_get_functiondef('agc_ctf_private.genesis_single_cases()'::regprocedure);
 if strpos(d,'generate_series(1,5)i')=0 then raise exception 'Unexpected single catalog';end if;
 execute replace(d,'generate_series(1,5)i','generate_series(1,6)i');
 d:=pg_get_functiondef('public.genesis_crypto_stage(int,int,text,boolean)'::regprocedure);
 if strpos(d,'not between 4 and 8')=0 then raise exception 'Unexpected single stage bounds';end if;
 execute replace(d,'not between 4 and 8','not between 4 and 9');
 d:=pg_get_functiondef('arena2035.catalog()'::regprocedure);
 if strpos(d,$old$Przesunięty zegar","category":"Cryptography","difficulty":8}]'::jsonb$old$)=0 then raise exception 'Unexpected arena catalog';end if;
 execute replace(d,$old$Przesunięty zegar","category":"Cryptography","difficulty":8}]'::jsonb$old$,
  $new$Przesunięty zegar","category":"Cryptography","difficulty":8},{"id":1006,"title":"CR-006 · Pakiet minimalny","category":"Cryptography","difficulty":8}]'::jsonb$new$);
 d:=pg_get_functiondef('arena2035.case_data(integer,uuid)'::regprocedure);
 if strpos(d,'between 1001 and 1005')=0 then raise exception 'Unexpected arena case bounds';end if;
 execute replace(d,'between 1001 and 1005','between 1001 and 1006');
 d:=pg_get_functiondef('public.agc_arena_match(text,jsonb)'::regprocedure);
 if strpos(d,'between 1001 and 1005')=0 or strpos(d,'m in (1003,1004,1005)')=0 then raise exception 'Unexpected multiplayer review implementation';end if;
 execute replace(replace(d,'between 1001 and 1005','between 1001 and 1006'),'m in (1003,1004,1005)','m in (1003,1004,1005,1006)');
end $migration$;
