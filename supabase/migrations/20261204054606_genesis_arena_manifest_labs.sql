create function agc_ctf_private.crypto_manifest(m int,seed text) returns jsonb language plpgsql immutable strict set search_path='' as $$
declare h bytea:=sha256(convert_to(seed||':manifest:'||m,'UTF8')); anchor int:=900+get_byte(h,0); lag int:=5+get_byte(h,1)%12;
 ids text[]; dig text:=encode(sha256(convert_to(seed||'release','UTF8')),'hex'); alt text:=encode(sha256(convert_to(seed||'staging','UTF8')),'hex'); yes boolean:=get_byte(h,2)%2=0;
 docs jsonb; ans text[]; q text[]; hints text[]; brief text; review text; title text; idx int:=case when yes then 2 else 1 end;
begin
 select array_agg('R'||i order by md5(seed||i)) into ids from generate_series(1,8)i;
 if m=1 then
 title:='CR-001 · Brakujące poświadczenie';
 brief:='Odtwórz nieobecny wpis manifestu z niezależnego dziennika przejrzystości. Podpis musi pochodzić od dwóch różnych uprawnionych osób, dotyczyć właściwego skrótu i istnieć przed zamknięciem okna. Sprawdź późniejszy dowód unieważnienia, zanim dopuścisz obraz.';
 docs:=jsonb_build_object('01-polityka.txt',format('Wydanie PROD. SHA256=%s. Okno UTC do %s włącznie. Rejestrator LOG wyprzedza UTC o %s s. Wymagane role BUILD i AUDIT; dwa klucze jednej osoby liczą się jako jeden podpis. Unieważnienie działa od podanej sekundy UTC włącznie.',dig,anchor,lag),
 '02-manifest.txt',format(E'BUILD | A | UTC %s | digest %s | podpis OK\nAUDIT | [brak odsyłacza]',anchor-8,dig),
 '03-dziennik.txt',format(E'ID | osoba | rola | czas LOG | digest | podpis\n%s | B | AUDIT | %s | %s | OK\n%s | A | AUDIT | %s | %s | OK\n%s | C | AUDIT | %s | %s | OK\n%s | D | AUDIT | %s | %s | OK',ids[1],anchor+lag-2,dig,ids[2],anchor+lag-5,dig,ids[3],anchor+lag-9,alt,ids[4],anchor+lag+1,dig),
 '04-kontrola.txt',format('Klucz B unieważniono od UTC %s. Oceniaj podpis według czasu jego złożenia.',anchor-2+case when yes then 1 else 0 end));
 ans:=array[ids[1],(anchor-2)||'|B',case when yes then 'DOPUSC' else 'WSTRZYMAJ' end];
 q:=array['Podaj ID brakującego wpisu z dziennika, przed oceną unieważnienia.','Podaj UTC_PODPISU|OSOBA dla odtworzonego wpisu.','Zastosuj kontrolę unieważnienia: DOPUSC lub WSTRZYMAJ.'];
 review:='Wpis tej samej osoby nie tworzy kworum. Wpis dla innego skrótu oraz podpis po terminie odpadają. Od czasu LOG odejmij przesunięcie. Porównaj wynik z chwilą skuteczności unieważnienia.';
 else
 title:='CR-002 · Rozwidlenie manifestu';
 brief:='Po rotacji kluczy dwa niezależne lustra oferują tę samą wersję manifestu. Zrekonstruuj łańcuch od przypiętego punktu zaufania i oddziel ważny podpis od prawa do publikacji w produkcji. Skonfrontuj zaakceptowaną gałąź z dziennikiem monitora.';
 docs:=jsonb_build_object('01-polityka.txt',format('Kotwica C%s zatwierdza przejście K0 → K1 dla PROD od epoki %s. K0 po tej granicy: tylko ARCHIVE. Wersja docelowa %s. Odbiór wymaga zgodności skrótu głowy z niezależnym monitorem.',anchor,anchor,anchor+1),
 '02-manifesty.txt',format(E'ID | rodzic | epoka | klucz | zakres | skrót treści | podpis\n%s | C%s | %s | K1 | PROD | %s | OK\n%s | C%s | %s | K0 | PROD | %s | OK\n%s | C%s | %s | K1 | PROD | %s | OK\n%s | %s | %s | K1 | PROD | %s | OK\n%s | %s | %s | K1 | PROD | %s | OK',ids[1],anchor,anchor,alt,ids[2],anchor,anchor,dig,ids[3],anchor-1,anchor,alt,ids[4],ids[1],anchor+1,dig,ids[5],ids[2],anchor+1,alt),
 '03-monitor.txt',format('Monitor niezależny: epoka %s; SHA256 zatwierdzonej treści %s. Przy różnicy zatrzymaj synchronizację.',anchor+1,case when yes then dig else alt end));
 ans:=array[ids[1]||'|'||ids[4],ids[2]||'|K0',case when yes then 'SYNCHRONIZUJ' else 'IZOLUJ' end];
 q:=array['Podaj ID_RODZICA|ID_GŁOWY dla pełnej autoryzowanej ścieżki.','Podaj ID_WPISU|KLUCZ dla podpisanego rozwidlenia bez uprawnienia PROD bezpośrednio za kotwicą.','Porównaj głowę z monitorem: SYNCHRONIZUJ albo IZOLUJ.'];
 review:='Zacznij od dokładnego ID kotwicy. Klucz K0 po rotacji może dawać poprawny podpis, ale utracił zakres PROD. Dziecko tej gałęzi dziedziczy zerwany łańcuch zaufania. Na końcu porównaj skrót treści z monitorem.';
 end if;
 hints:=array['Zacznij od ograniczeń polityki.','Odrzuć kandydatów według czasu, zakresu i tożsamości.','Sprawdź zależności względem kotwicy lub wcześniejszego podpisu.','Zastosuj końcowy dowód kontrolny do wybranego wpisu.'];
 return jsonb_build_object('title',title,'level',8,'category','Cryptography','brief',brief,'files',docs,'answers',ans,'prompts',q,'hints',hints,'review',review||' Wynik tej instancji: '||array_to_string(ans,' → '));
end $$;
revoke all on function agc_ctf_private.crypto_manifest(int,text) from public,anon,authenticated;
alter table agc_ctf_private.bin_progress drop constraint bin_progress_mission_check,add check(mission between 1 and 5);
create function public.genesis_crypto_stage(p_mission int,p_step int default null,p_answer text default null,p_repeat boolean default false) returns jsonb language plpgsql security definer set search_path='' as $$
declare u uuid:=auth.uid(); p agc_ctf_private.bin_progress; c jsonb; ok boolean:=false;
begin
 perform agc_ctf_private.require_mode('single');
 if u is null or p_mission is null or p_mission not in(4,5) then raise exception 'Brak misji';end if;
 select agc_ctf_private.crypto_manifest(p_mission-3,seed::text||u::text) into strict c from agc_ctf_private.integrity_variant_key;
 insert into agc_ctf_private.bin_progress(member,mission) values(u,p_mission) on conflict do nothing;
 select * into strict p from agc_ctf_private.bin_progress where member=u and mission=p_mission for update;
 if p_repeat and p.step=3 then update agc_ctf_private.bin_progress set step=0 where member=u and mission=p_mission returning * into p;
 elsif p.step<3 and p_step=p.step and upper(trim(p_answer))=c->'answers'->>p.step then
 update agc_ctf_private.bin_progress set step=step+1,completed=completed or step=2,changed=clock_timestamp() where member=u and mission=p_mission returning * into p;ok:=true;end if;
 return (c-'answers'-'review')||jsonb_build_object('accepted',ok,'operator',left(md5(u::text),8),'completed',p.completed,'step',p.step,'review',case when p.step=3 then c->>'review' end);
end $$;
revoke all on function public.genesis_crypto_stage(int,int,text,boolean) from public,anon;grant execute on function public.genesis_crypto_stage(int,int,text,boolean) to authenticated;
do $$ declare d text;begin
 d:=pg_get_functiondef('agc_ctf_private.genesis_single_cases()'::regprocedure);
 d:=replace(d,'end $function$','end $function$');d:=replace(d,'prefix)::jsonb);','prefix)::jsonb) || (select jsonb_agg(agc_ctf_private.crypto_manifest(i,digest::text) - ''files'' - ''answers'' - ''prompts'' - ''review'' - ''hints'' order by i) from generate_series(1,2)i);');
 if strpos(d,'generate_series(1,2)')=0 then raise exception 'case template mismatch';end if;execute d;
 d:=pg_get_functiondef('arena2035.catalog()'::regprocedure);d:=replace(d,'select jsonb_agg','select (select jsonb_agg');d:=replace(d,'between 23 and 28','between 23 and 28) || ''[{"id":1001,"title":"CR-001 · Brakujące poświadczenie","category":"Cryptography","difficulty":8},{"id":1002,"title":"CR-002 · Rozwidlenie manifestu","category":"Cryptography","difficulty":8}]''::jsonb');execute d;
 d:=pg_get_functiondef('arena2035.case_data(integer,uuid)'::regprocedure);execute replace(d,'select case when','select case when m in(1001,1002) then agc_ctf_private.crypto_manifest(m-1000,s::text) when');
 d:=pg_get_functiondef('public.agc_arena_match(text,jsonb)'::regprocedure);
 d:=replace(d,'select difficulty into strict diff from agc_ctf_private.operation_catalog where mission=m;','if m in(1001,1002) then diff:=8;else select difficulty into strict diff from agc_ctf_private.operation_catalog where mission=m;end if;');
 d:=replace(d,'''files'',pack->''files''','''prompts'',pack->''prompts'',''files'',pack->''files''');
 d:=replace(d,'''hint'',(''[[','''hint'',case when m in(1001,1002) then pack->''hints''->>(st-1) else (''[[');d:=replace(d,'(m-23)->>(st-1));','(m-23)->>(st-1) end);');execute d;
end $$;
