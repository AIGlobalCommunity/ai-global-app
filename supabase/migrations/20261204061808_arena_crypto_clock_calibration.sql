-- CR-005 is a defensive audit of synthetic telemetry; the answer key never leaves the server.
alter function agc_ctf_private.crypto_manifest(integer,text) rename to crypto_manifest_first_four;

create function agc_ctf_private.crypto_manifest(m integer,seed text) returns jsonb
language plpgsql immutable strict set search_path='' as $case$
declare
 h bytea:=sha256(convert_to(seed||':clock-audit:'||m,'UTF8'));
 t int:=125000+get_byte(h,0)*1000;
 ax int:=t+25+get_byte(h,1); bx int:=t-25-get_byte(h,2);
 da int:=1020+20*(get_byte(h,3)%3); db int:=940+20*(get_byte(h,4)%3);
 signed_ms int:=case when get_byte(h,5)%2=0 then 700 else 800 end;
 recv_ms int:=850; seq int:=200+get_byte(h,6);
 coverage int:=seq-(get_byte(h,7)%2);
 key text:='REL-'||upper(substr(encode(h,'hex'),17,6));
 ids text[]; lines text; verdict text; answer text[];
begin
 if m between 1 and 4 then return agc_ctf_private.crypto_manifest_first_four(m,seed); end if;
 if m<>5 then raise exception 'Brak misji';end if;
 select array_agg('Z'||i order by md5(seed||i)) into ids from generate_series(1,6)i;
 select string_agg(row_data,chr(10) order by md5(seed||row_data)) into lines from unnest(array[
  format('%s %s PROD A PODPIS %s',ids[1],key,ax+da*signed_ms/1000),
  format('%s %s PROD B ODBIOR %s',ids[2],key,bx+db*recv_ms/1000),
  format('%s %s PROD UTC CHECKPOINT %s',ids[3],key,t+900),
  format('%s %s LAB B ODBIOR %s',ids[4],key,bx+db*650/1000),
  format('%s ARCH-0 PROD A PODPIS %s',ids[5],ax+da*650/1000),
  format('%s %s PROD UTC CHECKPOINT %s',ids[6],key,t+600)
 ]) as data(row_data);
 verdict:=case when signed_ms=800 then 'WSTRZYMAJ|OKNO' when coverage<seq then 'WSTRZYMAJ|ARCHIWUM' else 'DOPUSC|OK' end;
 answer:=array[(t+signed_ms)||'|'||(t+recv_ms),ids[1]||'|'||ids[2]||'|'||ids[3],verdict];
 return jsonb_build_object(
 'title','CR-005 · Przesunięty zegar','level',8,'category','Cryptography',
 'brief','Dwa rejestratory pracują z różną szybkością. Skalibruj je na dwóch impulsach wzorcowych, ustal kolejność zdarzeń i wydaj decyzję o podpisanym wydaniu.',
 'files',jsonb_build_object(
 '01-polityka.txt',format('Oceniaj wyłącznie %s, kanał PROD. Wszystkie wartości to całkowite milisekundy od tej samej epoki. Podpis musi wypaść w oknie UTC [%s,%s), prawa granica jest wyłączna. Następnie musi nastąpić odbiór i późniejszy podpisany checkpoint pokrywający numer odbioru. Jeżeli oba wymagania nie są spełnione, priorytet ma naruszenie okna.',key,t+200,t+800),
 '02-impulsy-kalibracji.csv',format(E'UTC,A,B\n%s,%s,%s\n%s,%s,%s',t,ax,bx,t+1000,ax+da,bx+db),
 '03-zdarzenia.txt','ID / wydanie / kanał / zegar / zdarzenie / odczyt [ms]'||chr(10)||lines,
 '04-rejestr.txt',format('Wzorzec UTC jest podpisany. Pomiędzy impulsami upływ czasu w A i B jest liniowy. Odbiór %s ma numer %s. Checkpoint %s pokrywa numery do %s włącznie; wcześniejszy %s obejmuje tylko starsze wpisy.',ids[2],seq,ids[3],coverage,ids[6])),
 'prompts',array['Skalibruj A i B. Podaj UTC_PODPISU|UTC_ODBIORU w ms.','Zbuduj łańcuch PROD. Podaj ID_PODPISU|ID_ODBIORU|ID_CHECKPOINTU po odbiorze.','Podaj decyzję: DOPUSC|OK, WSTRZYMAJ|OKNO lub WSTRZYMAJ|ARCHIWUM.'],
 'hints',array['Odczytaj dwie pary dla każdego zegara. Nie zakładaj stałego przesunięcia.','Odejmij pierwszy odczyt lokalny i pomnóż przez iloraz: różnica UTC / różnica lokalna.','Odrzuć LAB i poprzednie wydanie. Ułóż zdarzenia na wspólnej osi UTC.','Najpierw sprawdź prawą granicę okna, potem zakres checkpointu.'],
 'answers',answer,'review','Jeden impuls usuwa przesunięcie, ale nie pozwala obliczyć tempa zegara. Dwie kotwice wyznaczają przeliczenie liniowe. Po nim podpis, odbiór i checkpoint porównuje się w UTC; sam poprawny podpis nie gwarantuje dopuszczenia wydania. Wynik tej instancji: '||array_to_string(answer,' → '));
end $case$;

revoke all on function agc_ctf_private.crypto_manifest(integer,text) from public,anon,authenticated;
alter table agc_ctf_private.bin_progress drop constraint bin_progress_mission_check,add check(mission between 1 and 8);

do $migration$
declare d text;
begin
 d:=pg_get_functiondef('agc_ctf_private.genesis_single_cases()'::regprocedure);
 if strpos(d,'generate_series(1,4)i')=0 then raise exception 'Unexpected single catalog';end if;
 execute replace(d,'generate_series(1,4)i','generate_series(1,5)i');
 d:=pg_get_functiondef('public.genesis_crypto_stage(int,int,text,boolean)'::regprocedure);
 if strpos(d,'not between 4 and 7')=0 then raise exception 'Unexpected single stage bounds';end if;
 execute replace(d,'not between 4 and 7','not between 4 and 8');
 d:=pg_get_functiondef('arena2035.catalog()'::regprocedure);
 if strpos(d,$old$dwóch weryfikatorów","category":"Cryptography","difficulty":8}]'::jsonb$old$)=0 then raise exception 'Unexpected arena catalog';end if;
 execute replace(d,$old$dwóch weryfikatorów","category":"Cryptography","difficulty":8}]'::jsonb$old$,
  $new$dwóch weryfikatorów","category":"Cryptography","difficulty":8},{"id":1005,"title":"CR-005 · Przesunięty zegar","category":"Cryptography","difficulty":8}]'::jsonb$new$);
 d:=pg_get_functiondef('arena2035.case_data(integer,uuid)'::regprocedure);
 if strpos(d,'between 1001 and 1004')=0 then raise exception 'Unexpected arena case bounds';end if;
 execute replace(d,'between 1001 and 1004','between 1001 and 1005');
 d:=pg_get_functiondef('public.agc_arena_match(text,jsonb)'::regprocedure);
 if strpos(d,'between 1001 and 1004')=0 or strpos(d,'m in (1003,1004)')=0 then raise exception 'Unexpected multiplayer review implementation';end if;
 execute replace(replace(d,'between 1001 and 1004','between 1001 and 1005'),'m in (1003,1004)','m in (1003,1004,1005)');
end $migration$;
