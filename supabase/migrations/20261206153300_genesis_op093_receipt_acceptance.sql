-- Add independent receipt validation to the last stage of OP093.
do $upgrade$
declare original text; revised text;
begin
 original:=pg_get_functiondef('agc_ctf_private.field_sim_case(integer,text)'::regprocedure);
 if strpos(original,'/evidence/export-receipts.csv')=0 then
  revised:=replace(original,$old$  -- Byte range from a synthetic 32-byte image. Report raw hex, not computed for learner.
  raw:=h;origin:=encode(raw,'hex');offset_:=2+a%12;length_:=4+b%6;
  packet:=jsonb_build_object('/evidence/disk-sample.hex',origin);
  board:=jsonb_build_object('kind','range','case',ids[1],'hex',origin,'size',32,'offset',offset_,'length',length_);
  reference:='Odczytaj wyłącznie zlecony zakres modelu obrazu. Offset liczony od 0, długość w bajtach. Zaznacz zakres na planszy i porównaj odczyt z plikiem w konsoli. Nie modyfikuj danych.';
  rule:='CASE|OFFSET|LICZBA_BAJTÓW|HEX (bez spacji, małe litery).';
  ans:=ids[1]||'|'||offset_||'|'||length_||'|'||encode(substring(raw from offset_+1 for length_),'hex');$old$,$new$  -- A valid hash is insufficient unless the receipt covers the requested bytes.
  raw:=h;origin:=encode(raw,'hex');offset_:=2+a%12;length_:=4+b%6;
  packet:=jsonb_build_object('/evidence/disk-sample.hex',origin);
  reference:='id,offset,length,receipt,sha256,filename';
  word:=encode(substring(raw from offset_+1 for length_),'hex');
  best:=null;
  for i in 1..3 loop
   k:=1+(i+rot-1)%3;
   u:=case when k=2 then offset_+1 else offset_ end;
   copy_:=encode(substring(raw from u+1 for length_),'hex');
   if k=3 then copy_:=(case when substr(copy_,1,1)='0' then '1' else '0' end)||substr(copy_,2); end if;
   digest:=encode(sha256(convert_to(copy_,'UTF8')),'hex');
   if k=1 and c%3=2 then digest:=repeat('0',64); end if;
   if k=1 and c%3=0 then best:=i; end if;
   packet:=packet||jsonb_build_object('/evidence/export-'||i||'.hex',copy_);
   reference:=reference||chr(10)||concat_ws(',',ids[i],u,length_,case when k=1 and c%3=1 then 'DRAFT' else 'SIGNED' end,digest,'export-'||i||'.hex');
  end loop;
  packet:=packet||jsonb_build_object('/evidence/export-receipts.csv',reference);
  board:=jsonb_build_object('kind','range','case',ids[6],'hex',origin,'size',32,'offset',offset_,'length',length_);
  reference:='Odbiór kopii: najpierw ustal bajty wskazanego zakresu (offset od zera). Potem odczytaj /evidence/export-receipts.csv. Przyjmij wyłącznie eksport z podpisanym pokwitowaniem dla dokładnego zakresu, treścią zgodną ze źródłem i poprawnym SHA-256. Skróty dotyczą dokładnej treści tekstowej plików .hex (małe litery, bez końcowego znaku nowej linii). Sprawdź każdy plik w konsoli. Poprawny skrót nie dowodzi kompletności ani poprawności zakresu. Jeśli żaden eksport nie przechodzi wszystkich warunków, wstrzymaj odbiór.';
  rule:='CASE|ACCEPT lub HOLD|ID przyjętego eksportu lub NONE|HEX OCZEKIWANEGO ZAKRESU (małe litery, bez spacji).';
  ans:=ids[6]||'|'||case when best is null then 'HOLD|NONE' else 'ACCEPT|'||ids[best] end||'|'||word;$new$);
  if revised=original then raise exception 'OP093 range definition changed';end if;
  execute revised;
 end if;
 select pg_get_functiondef('agc_ctf_private.agc_ctf_help(integer,text)'::regprocedure) into original;
 revised:=replace(original,$old$'Offset od zera, długość w bajtach.'$old$,$new$'Sprawdź zakres, pokwitowanie, treść i SHA-256 każdej kopii.'$new$);
 if revised<>original then execute revised; end if;
end $upgrade$;
