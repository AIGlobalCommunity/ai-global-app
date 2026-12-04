alter function agc_ctf_private.crypto_manifest(integer,text) rename to crypto_manifest_first_seven;
create function agc_ctf_private.crypto_manifest(m integer,seed text) returns jsonb
language plpgsql immutable strict set search_path='' as $case$
declare h bytea:=sha256(convert_to(seed||':dedup-audit','UTF8')); hx text:=encode(h,'hex');
 base_no int:=120+get_byte(h,0); live text:=upper(substr(hx,1,8)); other text:=upper(substr(hx,9,8));
 release_id text:='REL-'||upper(substr(hx,17,5)); p text[]; a text[]; b text[];
 include_auditor boolean:=get_byte(h,10)%2=0; relevant_retry boolean:=get_byte(h,11)%2=0;
 right_keys text[]; left_rows text; right_rows text; staff text; matched text; final_a int; inflated int;
begin
 if m between 1 and 7 then return agc_ctf_private.crypto_manifest_first_seven(m,seed);end if;
 if m<>8 then raise exception 'Brak misji';end if;
 if other=live then other:='00000000';if other=live then other:='00000001';end if;end if;
 select array_agg('A'||lpad(x::text,2,'0') order by md5(seed||':a:'||x)),
        array_agg('B'||lpad(x::text,2,'0') order by md5(seed||':b:'||x)) into a,b from generate_series(1,5)x;
 select array_agg(substr(upper(encode(sha256(convert_to(seed||':keyspace','UTF8')),'hex')),1,4)||lpad(x::text,2,'0') order by x) into p from generate_series(1,7)x;
 right_keys:=array[p[2],p[4],p[6],p[1],p[7]];
 select string_agg(row_data,chr(10) order by md5(seed||row_data)) into left_rows from unnest(array[
  format('%s;%s;%s;%s;OK',a[1],base_no,live,p[1]),format('%s;%s;%s;%s;OK',a[2],base_no+1,live,p[2]),
  format('%s;%s;%s;%s;OK',a[3],base_no+2,other,p[3]),format('%s;%s;%s;%s;OK',a[4],base_no+3,live,p[4]),
  format('%s;%s;%s;%s;NIEWAZNY',a[5],base_no+4,live,p[5])
 ]) q(row_data);
 select string_agg(format('%s;%s;%s;%s;OK',b[x],lpad(numbers[x]::text,5,'0'),lower(digests[x]),lower(substr(right_keys[x],1,2)||':'||substr(right_keys[x],3,2)||':'||substr(right_keys[x],5,2))),chr(10) order by md5(seed||':row:'||x))
 into right_rows
 from (select array[base_no+1,base_no+3,base_no+6,base_no,base_no+7] as numbers,array[live,live,case when relevant_retry then live else other end,other,live] as digests) t cross join generate_series(1,5)x;
 select string_agg(row_data,chr(10) order by md5(seed||row_data)) into staff from unnest(array[
  format('%s;BUILDER-1;W;TAK',p[1]),format('%s;AUDYTOR-1;A;TAK',p[2]),format('%s;AUDYTOR-3;A;TAK',p[3]),format('%s;BUILDER-2;W;TAK',p[4]),
  format('%s;AUDYTOR-4;A;TAK',p[5]),format('%s;AUDYTOR-1;A;TAK',p[6]),format('%s;AUDYTOR-2;A;%s',p[7],case when include_auditor then 'TAK' else 'NIE' end)
 ]) q(row_data);
 select string_agg(k||'='||v,',' order by k collate "C") into matched from (values(a[2],b[1]),(a[4],b[2])) x(k,v);
 final_a:=case when include_auditor then 2 else 1 end;
 inflated:=final_a+1+case when relevant_retry then 1 else 0 end;
 return jsonb_build_object('title','CR-008 · Ukryty duplikat','level',8,'category','Cryptography',
  'brief','Dwa eksporty manifestu zawyżyły liczbę podpisów. Zszyj te same obserwacje, a potem rozlicz rzeczywiste osoby i zdecyduj, czy wydanie ma niezależne kworum.',
  'files',jsonb_build_object(
   '01-reguly.txt',format('Wydanie %s, oczekiwany skrót %s. Para przedstawia to samo zdarzenie wyłącznie wtedy, gdy zgadzają się numer podpisu, skrót i odcisk klucza. Numer to liczba: zera z przodu nie mają znaczenia. Skrót porównuj bez uwzględniania wielkości liter, odcisk dodatkowo bez dwukropków. Przy kworum odrzuć inny skrót, nieważny podpis i brak upoważnienia. W każdej roli W (wydanie) lub A (audyt) licz osobę, nie klucz. Minimum: 2 osoby w każdej roli.',release_id,live),
   '02-eksport-lewy.csv','ID;NUMER;SKROT;ODCISK;PODPIS'||chr(10)||left_rows,
   '03-eksport-prawy.csv','ID;NUMER;SKROT;ODCISK;PODPIS'||chr(10)||right_rows,
   '04-rejestr-osob.csv','ODCISK;OSOBA;ROLA;PROD'||chr(10)||staff,
   '05-raport.txt',format('Stary dashboard pokazał %s kwalifikujących się wpisów audytowych przed deduplikacją zdarzeń i osób. Porównaj tę wartość ze skorygowanym licznikiem audytorów. Raport ma podać różnicę w liczbie oraz decyzję o wydaniu.',inflated)),
  'prompts',array['Połącz te same zdarzenia. Podaj pary Axx=Byy rozdzielone przecinkiem, w kolejności po ID z lewego eksportu.','Policz uprawnione osoby po deduplikacji. Podaj W=<liczba>|A=<liczba>.','Podaj DOPUSC|ROZNICA albo WSTRZYMAJ|ROZNICA, gdzie różnica dotyczy audytorów.'],
  'hints',array['Ten sam numer nie wystarczy: porównaj wszystkie trzy pola.','Najpierw znormalizuj format, potem paruj eksporty bez używania rekordu dwa razy.','Dwa różne odciski mogą należeć do tej samej osoby.','Porównuj próg z liczbą osób, a nie z liczbą zielonych wierszy.'],
  'answers',array[matched,'W=2|A='||final_a,(case when final_a=2 then 'DOPUSC|' else 'WSTRZYMAJ|' end)||(inflated-final_a)],
  'review',format('Po scaleniu luster zostają dwie osoby od wydania i %s z audytu. Dashboard zawyżył licznik audytorów o %s. Dwie różne obserwacje mogą wskazywać tę samą osobę; sam numer nie jest identyfikatorem podpisu. Pary: %s.',final_a,inflated-final_a,matched));
end $case$;
revoke all on function agc_ctf_private.crypto_manifest(integer,text) from public,anon,authenticated;
alter table agc_ctf_private.bin_progress drop constraint bin_progress_mission_check,add check(mission between 1 and 11);
do $migration$
declare d text;
begin
 d:=pg_get_functiondef('agc_ctf_private.genesis_single_cases()'::regprocedure);
 if strpos(d,'generate_series(1,7)i')=0 then raise exception 'Unexpected single catalog';end if;
 execute replace(d,'generate_series(1,7)i','generate_series(1,8)i');
 d:=pg_get_functiondef('public.genesis_crypto_stage(int,int,text,boolean)'::regprocedure);
 if strpos(d,'not between 4 and 10')=0 or strpos(d,$old$case when p_mission=10 and p.step=0$old$)=0 then raise exception 'Unexpected single grading';end if;
 d:=replace(d,'not between 4 and 10','not between 4 and 11');
 d:=replace(d,$old$case when p_mission=10 and p.step=0$old$,$new$case when p_mission=11 and p.step=0 then (c->'files')-'04-rejestr-osob.csv'-'05-raport.txt' when p_mission=11 and p.step=1 then (c->'files')-'05-raport.txt' when p_mission=10 and p.step=0$new$);
 execute d;
 d:=pg_get_functiondef('arena2035.catalog()'::regprocedure);
 if strpos(d,$old$Przerwana ciągłość","category":"Cryptography","difficulty":8}]'::jsonb$old$)=0 then raise exception 'Unexpected arena catalog';end if;
 execute replace(d,$old$Przerwana ciągłość","category":"Cryptography","difficulty":8}]'::jsonb$old$,
  $new$Przerwana ciągłość","category":"Cryptography","difficulty":8},{"id":1008,"title":"CR-008 · Ukryty duplikat","category":"Cryptography","difficulty":8}]'::jsonb$new$);
 d:=pg_get_functiondef('arena2035.case_data(integer,uuid)'::regprocedure);
 if strpos(d,'between 1001 and 1007')=0 then raise exception 'Unexpected arena case bounds';end if;
 execute replace(d,'between 1001 and 1007','between 1001 and 1008');
 d:=pg_get_functiondef('public.agc_arena_match(text,jsonb)'::regprocedure);
 if strpos(d,'between 1001 and 1007')=0 or strpos(d,'m in (1003,1004,1005,1006,1007)')=0 or strpos(d,$old$case when m=1007 and next_stage=1$old$)=0 then raise exception 'Unexpected multiplayer grading';end if;
 d:=replace(replace(d,'between 1001 and 1007','between 1001 and 1008'),'m in (1003,1004,1005,1006,1007)','m in (1003,1004,1005,1006,1007,1008)');
 d:=replace(d,$old$case when m=1007 and next_stage=1$old$,$new$case when m=1008 and next_stage=1 then (pack->'files')-'04-rejestr-osob.csv'-'05-raport.txt' when m=1008 and next_stage=2 then (pack->'files')-'05-raport.txt' when m=1007 and next_stage=1$new$);
 execute d;
end $migration$;
