create schema if not exists auth;
create schema if not exists agc_ctf_private;
create role anon;create role authenticated;create role authenticator noinherit login password 'local-arena';
grant anon,authenticated to authenticator;
create table auth.users(id uuid primary key,is_anonymous boolean,email_confirmed_at timestamptz,email text);
create function auth.uid() returns uuid language sql stable as $$select coalesce(nullif(current_setting('request.jwt.claim.sub',true),''),nullif(current_setting('request.jwt.claims',true),'')::jsonb->>'sub')::uuid$$;
create publication supabase_realtime;
create table agc_ctf_private.operation_catalog(mission int,title text,difficulty int,ready boolean);
create table agc_ctf_private.assessment_stage_map(mission int,stage int,assessment_version int,framework text,element_id text,facet text,weight int,difficulty int);
create table agc_ctf_private.assessment_stage_evidence(member_id uuid,framework text,element_id text,facet text,weight int,assistance text);
insert into agc_ctf_private.operation_catalog select * from jsonb_populate_recordset(null::agc_ctf_private.operation_catalog,'[{"mission":23,"title":"Raster Echo","difficulty":7,"ready":true},{"mission":24,"title":"Threshold Watch","difficulty":8,"ready":true},{"mission":25,"title":"Last Dispatch","difficulty":9,"ready":true},{"mission":26,"title":"Common Ground","difficulty":7,"ready":true},{"mission":27,"title":"Buffer Tide","difficulty":8,"ready":true},{"mission":28,"title":"Minimum Disclosure","difficulty":8,"ready":true}]');
insert into agc_ctf_private.assessment_stage_map select * from jsonb_populate_recordset(null::agc_ctf_private.assessment_stage_map,'[{"mission":23,"stage":1,"assessment_version":1,"framework":"nice","element_id":"K0914","facet":"raster","weight":10,"difficulty":7},{"mission":23,"stage":2,"assessment_version":1,"framework":"nice","element_id":"S0621","facet":"raster","weight":10,"difficulty":7},{"mission":23,"stage":3,"assessment_version":1,"framework":"nice","element_id":"T1324","facet":"raster","weight":10,"difficulty":7},{"mission":23,"stage":3,"assessment_version":1,"framework":"ecsf","element_id":"tasks:Identify, recover, extract, document and analyse digital evidence","facet":"raster","weight":10,"difficulty":7},{"mission":24,"stage":1,"assessment_version":1,"framework":"nice","element_id":"K1219","facet":"threshold","weight":10,"difficulty":8},{"mission":24,"stage":2,"assessment_version":1,"framework":"nice","element_id":"S0956","facet":"threshold","weight":10,"difficulty":8},{"mission":24,"stage":3,"assessment_version":1,"framework":"nice","element_id":"T1506","facet":"threshold","weight":10,"difficulty":8},{"mission":24,"stage":3,"assessment_version":1,"framework":"ecsf","element_id":"tasks:Execute the audit plan and collect evidence and measurements","facet":"threshold","weight":10,"difficulty":8},{"mission":25,"stage":1,"assessment_version":1,"framework":"nice","element_id":"K0946","facet":"handover","weight":10,"difficulty":9},{"mission":25,"stage":2,"assessment_version":1,"framework":"nice","element_id":"S0579","facet":"handover","weight":10,"difficulty":9},{"mission":25,"stage":3,"assessment_version":1,"framework":"nice","element_id":"T1241","facet":"handover","weight":10,"difficulty":9},{"mission":25,"stage":3,"assessment_version":1,"framework":"ecsf","element_id":"tasks:Identify, analyse, mitigate and communicate cybersecurity incidents","facet":"handover","weight":10,"difficulty":9},{"mission":26,"stage":1,"assessment_version":1,"framework":"nice","element_id":"K1015","facet":"shared-power","weight":10,"difficulty":7},{"mission":26,"stage":2,"assessment_version":1,"framework":"nice","element_id":"S0418","facet":"shared-power","weight":10,"difficulty":7},{"mission":26,"stage":3,"assessment_version":1,"framework":"nice","element_id":"T2031","facet":"shared-power","weight":10,"difficulty":7},{"mission":26,"stage":3,"assessment_version":1,"framework":"ecsf","element_id":"skills:Build resilience against points of failure across the architecture","facet":"shared-power","weight":10,"difficulty":7},{"mission":27,"stage":1,"assessment_version":1,"framework":"nice","element_id":"K1114","facet":"queue-sizing","weight":10,"difficulty":8},{"mission":27,"stage":2,"assessment_version":1,"framework":"nice","element_id":"S0854","facet":"queue-sizing","weight":10,"difficulty":8},{"mission":27,"stage":3,"assessment_version":1,"framework":"nice","element_id":"T1065","facet":"queue-sizing","weight":10,"difficulty":8},{"mission":27,"stage":3,"assessment_version":1,"framework":"ecsf","element_id":"skills:Assess the security and performance of solutions","facet":"queue-sizing","weight":10,"difficulty":8},{"mission":28,"stage":1,"assessment_version":1,"framework":"nice","element_id":"K1084","facet":"export-contract","weight":10,"difficulty":8},{"mission":28,"stage":2,"assessment_version":1,"framework":"nice","element_id":"S0814","facet":"export-contract","weight":10,"difficulty":8},{"mission":28,"stage":3,"assessment_version":1,"framework":"nice","element_id":"T1882","facet":"export-contract","weight":10,"difficulty":8},{"mission":28,"stage":3,"assessment_version":1,"framework":"ecsf","element_id":"tasks:Assist in designing, implementing, auditing and compliance testing activities in order to ensure cybersecurity and privacy compliance","facet":"export-contract","weight":10,"difficulty":8}]');
CREATE OR REPLACE FUNCTION agc_ctf_private.finale_case(m integer, secret text)
 RETURNS jsonb
 LANGUAGE plpgsql
 IMMUTABLE STRICT
 SET search_path TO ''
AS $function$
declare
 seed bytea:=sha256(convert_to(secret||':'||m,'UTF8'));
 ref text:=upper(substr(encode(seed,'hex'),1,6)); files jsonb; answers text[]; review text;
 a int:=65+get_byte(seed,4)%26; b int:=65+get_byte(seed,5)%26;
 gap int:=6+get_byte(seed,11)%19; parity int:=(a#b)#(get_byte(seed,10)%2); verdict text:=case when parity=(a#b) then 'VALID' else 'HOLD' end; word text; bits text; tp int:=12+get_byte(seed,6)%8; fp int:=1+get_byte(seed,7)%3;
 lim int:=fp+1; threshold int:=55+get_byte(seed,8)%11;
 t int:=480+get_byte(seed,9)%140; asset text:='RLY-'||ref;
 first_id text:='OBS-'||substr(ref,1,3); last_id text:='ACK-'||substr(ref,4,3);
begin
case m
when 23 then
 word:=chr(a)||chr(b);bits:=a::bit(8)::text||b::bit(8)::text;
 files:=jsonb_build_object('/evidence/frame.txt','FRAME '||ref||chr(10)||'B '||translate(substr(bits,9,8),'01','.X')||chr(10)||'P '||translate(parity::bit(8)::text,'01','.X')||chr(10)||'A '||translate(substr(bits,1,8),'01','.X'),
 '/evidence/decoder.txt','A potem B = dane. P = kontrola XOR obu wierszy. Czytaj od lewej (128,64,32,16,8,4,2,1). X=1, kropka=0. ASCII: A=65, B=66, ..., Z=90. Jeśli XOR zgadza się z P, oznacz VALID, w przeciwnym razie HOLD.');
 answers:=array[bits,a||'|'||b,ref||'|'||word||'|'||verdict];
 review:=format('W ramce %s wiersz B wydrukowano jako pierwszy. Nagłówki wyznaczają kolejność A, B. Zapis pikseli daje %s oraz %s. Po zsumowaniu wag otrzymujesz %s i %s, czyli litery %s. XOR tych bajtów wynosi %s przy wartości P równej %s. Do raportu wpisujesz %s. Kontrola wykrywa część błędów transmisji, lecz nie potwierdza tożsamości nadawcy.',ref,substr(bits,1,8),substr(bits,9),a,b,word,(a#b)::bit(8),parity::bit(8),verdict);
when 24 then
 files:=jsonb_build_object('/evidence/validation.csv',format(E'prog,TP,FP,FN,TN\n%s,%s,%s,1,%s\n%s,%s,%s,4,%s\n%s,%s,%s,2,%s',threshold-15,tp+1,lim+2,30-lim-2,threshold+15,tp-2,0,30,threshold,tp,fp,30-fp),
 '/evidence/mandate.txt',format('Próba %s. Dyżur może obsłużyć maksymalnie %s fałszywych alarmów. W granicach tego budżetu maksymalizuj TP. TP = wykryte incydenty, FP = fałszywe alarmy, FN = pominięte incydenty, TN = poprawnie pominięte przypadki neutralne. Pilot zachowuje kontrolę człowieka.',ref,lim));
 answers:=array[threshold::text,tp||'|'||fp||'|2',ref||'|'||threshold||'|'||(lim-fp)||'|PILOT'];
 review:=format('Zespół może przyjąć %s fałszywych alarmów. Próg %s wykrywa więcej incydentów, ale generuje %s fałszywych alarmów. Próg %s daje zero FP kosztem %s przeoczeń. Przy progu %s znajdujesz %s incydentów, %s fałszywych alarmów i 2 przeoczenia. Zostaje %s wolne miejsce. Decyzja PILOT dotyczy tej próby. Po zmianie profilu ruchu powtórz pomiar przed rozszerzeniem wdrożenia.',lim,threshold-15,lim+2,threshold+15,4,threshold,tp,fp,lim-fp);
when 25 then
 files:=jsonb_build_object('/evidence/dispatch.txt',format(E'08:00 — początek zmiany. Wszystkie czasy poniżej są minutami od północy UTC.\n%s m=%s zasób=%s dyspozytor potwierdza izolację; test odtworzenia nadal oczekuje.\nSIM-%s m=%s zasób=LAB ćwiczenie; przywrócenie potwierdzone w środowisku treningowym.\n%s m=%s zasób=%s SOC potwierdza przerwę w odbiorze sygnału.',last_id,t+gap,asset,ref,t+gap+2,first_id,t,asset),
 '/evidence/handover.txt','Kierownik zmiany wymaga dwóch identyfikatorów meldunków produkcyjnych od najwcześniejszego. Rozróżnij POTWIERDZONĄ izolację (CONTAINED) od potwierdzonego odtworzenia (RESTORED). Jeśli test produkcyjny oczekuje, przekaż sprawę zespołowi SRE z zadaniem VERIFY_RESTORE. Po udanym teście sprawę można zamknąć jako CLOSE.');
 answers:=array[first_id||','||last_id,asset||'|'||(t+gap-t)||'|CONTAINED',asset||'|SRE|VERIFY_RESTORE'];
 review:=format('Meldunek %s z minuty %s potwierdził utratę sygnału dla %s. Dopiero %s z minuty %s potwierdził izolację. Między tymi faktami upłynęło %s minut. Późniejszy sukces dotyczył LAB. Status produkcji pozostaje CONTAINED. SRE przejmuje sprawę, wykonuje test odtworzenia i dołącza wynik przed zamknięciem. W meldunku odróżnij zaobserwowany fakt, decyzję i brakujący dowód.',first_id,t,asset,last_id,t+gap,gap);
else raise exception 'Nieobsługiwana misja';
end case;
return jsonb_build_object('files',files,'answers',answers,'review',review||chr(10)||'Zapis etapów: '||array_to_string(answers,' → '));
end $function$
;
CREATE OR REPLACE FUNCTION agc_ctf_private.shadow_case(m integer, secret text)
 RETURNS jsonb
 LANGUAGE plpgsql
 IMMUTABLE STRICT
 SET search_path TO ''
AS $function$
declare
 seed bytea:=sha256(convert_to(secret||':'||m,'UTF8')); tag text:=upper(substr(encode(seed,'hex'),1,5));
 a text:='SW-'||substr(tag,1,3)||'A'; b text:='SW-'||substr(tag,3,3)||'B';
 shared text:='UPS-'||tag; spare text:='AUX-'||reverse(tag); mov text:=(array['A','B'])[1+get_byte(seed,4)%2];
 peak int:=24+get_byte(seed,2)%54; tail int:=peak-4-get_byte(seed,3)%15; reserve int:=4+get_byte(seed,4)%10;
 capacity int:=16*((peak+reserve+15)/16); mask int:=get_byte(seed,5)%3;
 partner text:='OPS-'||tag; col text:=(array['EMAIL','TELEFON','NR_PRACOWNIKA'])[mask+1];
 good text:='EXP-'||tag||'-'||((mask+1)%3); excess text:='EXP-'||tag||'-'||mask;
 other_id text:='EXP-'||tag||'-'||((mask+2)%3); exhibits jsonb; answers text[]; review text;
begin
 case m
 when 26 then
 exhibits:=jsonb_build_object('/evidence/topologia.txt',format(E'DEMO: SIM → SW-LAB → %s\nPROD B: B → %s → %s\nPROD A: A → %s → %s',spare,b,shared,a,shared),'/evidence/okno.txt',format('Do zmiany dopuszczono tylko tor %s. Wolna szafa z niezależnym obwodem: %s. W trakcie prac drugi tor musi pozostać czynny.',mov,spare));
 answers:=array[shared,a||'|'||b,mov||'|'||spare||'|ROZDZIEL'];
 review:=format('Ścieżka A prowadzi przez %s, a B przez %s. Obie kończą się w %s. Awaria tej szafy wyłączyłaby dwa tory pomimo osobnych przełączników. Wiersz DEMO opisuje makietę. Okno obejmuje tor %s, dlatego przenieś go do %s i potwierdź odbiór z obu torów przed zakończeniem prac. Raport dokumentuje projekt zmiany; jej skuteczność wymaga pomiaru po zmianie.',a,b,shared,mov,spare);
 when 27 then
 exhibits:=jsonb_build_object('/evidence/pomiary.csv',format(E'okno,odbior_MiB,wysylka_MiB\n1,6,11\n2,%s,8\n3,4,%s',peak+8,peak-tail+4),'/evidence/warunki.txt',format('Kolejka startuje od 0 MiB. Niewykorzystana obsługa nie przechodzi do następnego okna. Po obsłudze każdego okna zmierz zajętość. Do szczytu dodaj %s MiB rezerwy. Dostępne moduły: 16, 32, 48, 64, 80, 96 MiB.',reserve));
 answers:=array['0|'||peak||'|'||tail,'2|'||peak,(peak+reserve)||'|'||capacity||'|'||(capacity-peak-reserve)];
 review:=format('Okno 1: z 6 MiB można wysłać wszystkie 6, więc pozostaje 0. Okno 2: %s − 8 = %s MiB. Okno 3: %s + 4 − %s = %s MiB. Największe zapotrzebowanie występuje w oknie 2. Szczyt %s plus rezerwa %s daje minimum %s MiB. Moduł %s MiB zapewnia jeszcze %s MiB ponad wymaganie. Dobór według końcowego odczytu pominąłby chwilę największego obciążenia.',peak+8,peak,peak,peak-tail+4,tail,peak,reserve,peak+reserve,capacity,capacity-peak-reserve);
 when 28 then
 select string_agg(line,chr(10) order by line) into review from unnest(array[good||','||partner||',STAN+SPRAWA',excess||','||partner||',SPRAWA+'||col||'+STAN',other_id||',LAB,STAN+SPRAWA']) line;
 exhibits:=jsonb_build_object('/evidence/umowa.txt',format('Cel: partner %s aktualizuje status sprawy. Dopuszczone pola: SPRAWA i STAN. Wymagana jest zgodność odbiorcy i dokładnie tych dwóch pól.',partner),'/evidence/projekty.csv','projekt,odbiorca,pola'||chr(10)||review);
 answers:=array[good,excess||'|'||col,good||'|'||partner||'|RELEASE'];
 review:=format('Umowa wskazuje %s i pola SPRAWA oraz STAN. Projekt %s spełnia oba warunki. Projekt %s dotyczy tego samego odbiorcy, lecz dodaje %s, co umożliwia powiązanie sprawy z konkretną osobą. Projekt %s zachowuje dozwolone kolumny, ale wskazuje LAB. Wydaj wyłącznie %s i zachowaj wersję umowy przy decyzji. Nowy cel lub odbiorca wymaga ponownej oceny.',partner,good,excess,col,other_id,good);
 else raise exception 'Nieobsługiwana misja'; end case;
 return jsonb_build_object('files',exhibits,'answers',answers,'review',review||chr(10)||'Zapis etapów: '||array_to_string(answers,' → '));
end $function$
;