-- Individualize intermediate route labels; keep source S and destination T fixed.
do $patch$
declare def text:=pg_get_functiondef('agc_ctf_private.console_case_next(integer,text)'::regprocedure);
begin
 if strpos(def,'l1 int; l2 int;')=0 then raise exception 'Unexpected route generator';end if;
 def:=replace(def,'l1 int; l2 int;','l1 int; l2 int; names text[];');
 def:=replace(def,'ans:=array[''S>A>B>T|''||l1,''S>C>D>T|''||l2,concat_ws(''|'',missing,slow,decision)];',$new$
  names:=array(select 'N-'||tag||'-'||lpad((1+((x*3+d)%5))::text,2,'0') from generate_series(1,5) x order by x);
  -- Replace both endpoints using complete CSV fields only.
  for i in 1..5 loop
   a:=replace(replace(a,chr(10)||chr(64+i)||',',chr(10)||names[i]||','),','||chr(64+i)||',',','||names[i]||',');
   b:=replace(replace(b,chr(10)||chr(64+i)||',',chr(10)||names[i]||','),','||chr(64+i)||',',','||names[i]||',');
  end loop;
  files:=jsonb_build_object('/evidence/links.csv',a,'/evidence/path-policy.txt',format('Sieć jednokierunkowa. Przepływ %s wymaga capacity >= 8 na każdym odcinku UP, minimalnej sumy latency. Węzły S i T to źródło i cel. Raport trasa z węzłami rozdzielonymi >|SUMA_MS. Sprawdź również pozornie szybszy tor o małej pojemności.',tag));
  nextfiles:=jsonb_build_object('/evidence/links-retest.csv',b,'/evidence/change.txt',format('Niezależna sonda wykazała utratę odcinka %s do %s. Ponownie wybierz najkrótszy tor S do T o capacity >= 8 i wyłącznie UP. Raport TRASA|SUMA_MS.',names[1],names[2]));
  ans:=array[concat_ws('>','S',names[1],names[2],'T')||'|'||l1,concat_ws('>','S',names[3],names[4],'T')||'|'||l2,concat_ws('|',missing,slow,decision)];
$new$);
 if strpos(def,'names:=array(select')=0 then raise exception 'Route patch not applied';end if;
 execute def;
end $patch$;