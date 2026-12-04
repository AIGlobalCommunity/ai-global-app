-- Preserve started Single attempts and whole existing tournaments at edition 1.
alter table agc_ctf_private.bin_progress add column cr006_edition smallint not null default 1 check(cr006_edition in(1,2));
alter table agc_ctf_private.bin_progress alter column cr006_edition set default 2;
alter table arena2035.event add column cr006_edition smallint not null default 1 check(cr006_edition in(1,2));
alter table arena2035.event alter column cr006_edition set default 2;

create function agc_ctf_private.crypto_evidence_full(seed text) returns jsonb
language plpgsql immutable strict set search_path='' as $case$
declare
 h bytea:=sha256(convert_to(seed||':minimum-disclosure:v2','UTF8'));
 ids text[]; withdraw_idx int:=1+get_byte(h,0)%3; delta int:=get_byte(h,1)%2;
 late boolean:=get_byte(h,2)%2=0; gap int:=get_byte(h,3)%3;
 source text[]:=array['OBSERWATOR','AUDYT','DZIENNIK','LEDGER','WERYFIKACJA','CZUJNIK','BANK','OBSERWATOR','ARCHIWUM','KONTROLA','LAB','POSREDNIK','REGULACJE','REWIZJA','OBSERWATOR','REJESTR','DOSTAWCA'];
 claim text[]:=array['P+S','U+C','R','P+C','S+U','C+R','P+U','S+R','R','P+S+U+C+R','P+S+U+C+R','P+C+R','S+U','U+R','P+S','S+C','P+S+U'];
 bits int[]:=array[3,12,16,9,6,24,5,18,16,31,31,25,6,20,3,10,7];
 costs int[]:=array[2,2,2,3,3,4,2,3,1,1,1,3,2,2,2,3,2];
 access text[]:=array['PUBLICZNY','PUBLICZNY','PUBLICZNY','PUBLICZNY','PUBLICZNY','PUBLICZNY','PUBLICZNY','PUBLICZNY','PUBLICZNY','WEWNETRZNY','PUBLICZNY','UMOWA','UMOWA','UMOWA','UMOWA','PUBLICZNY','INNY_ODBIORCA'];
 ages int[]:=array[3,5,4,4,6,11,8,7,28,2,1,1,3,5,6,13,1];
 seal text[]:=array['OK','OK','OK','OK','OK','OK','OK','OK','OK','OK','NIEWAZNA','OK','OK','OK','OK','OK','OK'];
 eligible int[]; trial int[]; c int; i int; j int; k int; n int; phase int; sum_cost int;
 proof int; pubs text[]; grants text[]; cost_best int; length_best int; live_ids text; best_ids text;
 answers text[]:=array[]::text[]; inventory text; before_cost int; lim int;
begin
 if late then ages[12]:=25; end if;
 select array_agg('D'||lpad(x::text,2,'0') order by md5(seed||':id:'||x)) into ids from generate_series(1,17)x;
 for phase in 1..2 loop
  select array_agg(x order by x) into eligible from generate_series(1,17)x
   where seal[x]='OK' and ages[x]<=24 and
    (access[x]='PUBLICZNY' or phase=2 and access[x]='UMOWA') and (phase=1 or x<>withdraw_idx);
  n:=cardinality(eligible);
  cost_best:=2147483647;length_best:=2147483647;best_ids:=null;
  for i in 1..n loop
   for j in i..n loop
    for k in j..n loop
     trial:=case when i=j and j=k then array[eligible[i]] when j=k then array[eligible[i],eligible[j]]
       when i=j then null else array[eligible[i],eligible[j],eligible[k]] end;
     if trial is null then continue;end if;
     proof:=0;sum_cost:=0;pubs:='{}';grants:='{}';
     foreach c in array trial loop
      proof:=proof|bits[c];sum_cost:=sum_cost+costs[c]+delta;
      if (bits[c]&1)<>0 then pubs:=array_append(pubs,source[c]);end if;
      if (bits[c]&4)<>0 then grants:=array_append(grants,source[c]);end if;
     end loop;
     if proof<>31 or not exists(select from unnest(pubs)p cross join unnest(grants)u where p<>u) then continue;end if;
     if (sum_cost,cardinality(trial))>(cost_best,length_best) then continue;end if;
     select string_agg(ids[x],'+' order by ids[x] collate "C") into live_ids from unnest(trial)x;
     if (sum_cost,cardinality(trial))<(cost_best,length_best) or live_ids collate "C"<best_ids collate "C" then
      cost_best:=sum_cost;length_best:=cardinality(trial);best_ids:=live_ids;
     end if;
    end loop;
   end loop;
  end loop;
  if best_ids is null then raise exception 'Brak dopuszczalnego pakietu';end if;
  if phase=1 then before_cost:=cost_best;end if;
  answers:=array_append(answers,best_ids);
 end loop;
 lim:=cost_best-gap;
 answers:=array_append(answers,case when gap=0 then 'PRZEKAZ|'||cost_best else 'WSTRZYMAJ|'||gap end);
 select string_agg(format('%s;%s;%s;%s;%s;%s;%s',ids[x],source[x],claim[x],costs[x]+delta,access[x],seal[x],ages[x]),chr(10) order by ids[x] collate "C") into inventory from generate_series(1,17)x;
 return jsonb_build_object('title','CR-006 · Pakiet minimalny','edition',2,'level',8,'category','Cryptography',
  'brief','Skompletuj minimalny pakiet do audytu podpisanego wydania. Sprawdź pięć dowodów, ich świeżość i odbiorcę, a po wycofaniu jednej karty przelicz minimum.',
  'files',jsonb_build_object(
   '01-reguly.txt','Potwierdź pięć twierdzeń: P pochodzenie, S skrót, U upoważnienie, C ciągłość, R brak unieważnienia. Maksymalnie trzy karty, ważna pieczęć OK i wiek najwyżej 24 h. Dowody P i U muszą pochodzić od dwóch różnych wystawców. Najpierw minimalizuj koszt ujawnienia, potem liczbę kart, a przy remisie wybierz pierwszy alfabetycznie zestaw rosnących ID.',
   '02-stol-audytowy.csv','ID;WYSTAWCA;POKRYCIE;KOSZT;DOSTEP;PIECZEC;WIEK_H'||chr(10)||inventory,
   '03-odbiorca.txt',format('Etap 1: odbiorca publiczny, wyłącznie PUBLICZNY. Od etapu 2: audytor z umową może otrzymać PUBLICZNY i UMOWA. Karta %s jest wycofana niezależnie od odbiorcy. WEWNETRZNY i INNY_ODBIORCA nigdy nie są uprawnione. W etapie 3 obowiązuje limit ujawnienia %s. Gdy poprawiony pakiet przekracza limit, nie wysyłaj częściowego dowodu.',ids[withdraw_idx],lim)),
  'prompts',array['Zbuduj minimum dla odbiorcy publicznego. Podaj rosnące ID połączone +.','Po wycofaniu karty znajdź minimum dla audytora z umową. Podaj rosnące ID połączone +.','Podejmij decyzję o przekazaniu: PRZEKAZ|KOSZT albo WSTRZYMAJ|BRAKUJACY_LIMIT.'],
  'hints',array['Zacznij od pieczęci, wieku i właściwego odbiorcy.','Pięć oznaczeń nie wystarcza: źródła P i U nie mogą być jedną organizacją.','Sprawdź pary i trójki po ponownej selekcji dostępu; karta z umową może skrócić pakiet.','Porównuj limit do minimum dla obecnego odbiorcy, nie do pakietu publicznego.'],
  'review',format('Publiczny pakiet kosztował %s, pakiet dla audytora z umową po wycofaniu karty kosztował %s, a limit wynosił %s. Dane przekazuje się wyłącznie w minimalnym pełnym zakresie. Wynik tej instancji: %s.',before_cost,cost_best,lim,array_to_string(answers,' → ')),
  'answers',answers);
end $case$;
revoke all on function agc_ctf_private.crypto_evidence_full(text) from public,anon,authenticated;

do $migration$
declare d text;
begin
 d:=pg_get_functiondef('public.genesis_crypto_stage(int,int,text,boolean)'::regprocedure);
 if strpos(d,$old$select agc_ctf_private.crypto_manifest(p_mission-3,seed::text||u::text) into strict c$old$)=0 or strpos(d,'set step=0 where')=0 then raise exception 'Unexpected single progress implementation';end if;
 d:=replace(d,'p agc_ctf_private.bin_progress;','p agc_ctf_private.bin_progress; variant_seed text;');
 d:=replace(d,$old$select agc_ctf_private.crypto_manifest(p_mission-3,seed::text||u::text) into strict c$old$,$new$select seed::text||u::text into strict variant_seed$new$);
 d:=replace(d,'for update;','for update;
 c:=case when p_mission=9 and p.cr006_edition=2 then agc_ctf_private.crypto_evidence_full(variant_seed) else agc_ctf_private.crypto_manifest(p_mission-3,variant_seed) end;');
 d:=replace(d,'set step=0 where','set step=0,cr006_edition=case when p_mission=9 then 2 else p.cr006_edition end where');
 d:=replace(d,$old$returning * into p;
 elsif$old$,$new$returning * into p;
  if p_mission=9 then c:=agc_ctf_private.crypto_evidence_full(variant_seed);end if;
 elsif$new$);
 d:=replace(d,$old$'accepted',ok,'operator'$old$,$new$'accepted',ok,'solvedPacks',case when p_mission=9 and p.cr006_edition=2 then case when p.step>=2 then jsonb_build_array(c->'answers'->>0,c->'answers'->>1) when p.step=1 then jsonb_build_array(c->'answers'->>0) else '[]'::jsonb end end,'operator'$new$);
 if strpos(d,'''solvedPacks''')=0 then raise exception 'Unexpected single response';end if;
 if strpos(d,'if p_mission=9 then c:=')=0 then raise exception 'Unexpected replay implementation';end if;
 execute d;
 d:=pg_get_functiondef('public.agc_arena_match(text,jsonb)'::regprocedure);
 if strpos(d,'pack:=arena2035.case_data(m,sec);')=0 then raise exception 'Unexpected multiplayer case implementation';end if;
 d:=replace(d,'pack:=arena2035.case_data(m,sec);','pack:=case when m=1006 and ev.cr006_edition=2 then agc_ctf_private.crypto_evidence_full(sec::text) else arena2035.case_data(m,sec) end;');
 d:=replace(d,$old$'files',pack->'files','next'$old$,$new$'files',pack->'files','solvedPacks',case when m=1006 and ev.cr006_edition=2 then case when next_stage>=3 then jsonb_build_array(pack->'answers'->>0,pack->'answers'->>1) when next_stage=2 then jsonb_build_array(pack->'answers'->>0) else '[]'::jsonb end end,'next'$new$);
 if strpos(d,'''solvedPacks''')=0 then raise exception 'Unexpected multiplayer response';end if;
 execute d;
end $migration$;
