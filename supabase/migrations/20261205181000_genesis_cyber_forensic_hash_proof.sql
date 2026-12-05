-- Require independently calculated digest and vary valid row cardinality.
do $patch$
declare def text:=pg_get_functiondef('agc_ctf_private.forensic_evidence_case(integer,text)'::regprocedure);
begin
 if strpos(def,'for i in 1..6 loop')=0 then raise exception 'Unexpected generator';end if;
 def:=replace(def,'sig text; good boolean;','sig text; proof text; good boolean;');
 def:=replace(def,'selected:=''{}'';total:=0;','selected:=''{}'';total:=0;proof:=null;');
 def:=replace(def,'for i in 1..6 loop','for i in 1..8 loop');
 def:=replace(def,'k:=(i+rot)%6;id:=','k:=case when i<=6 then (i+rot)%6 else get_byte(h,st*4+i)%6 end;id:=');
 def:=replace(def,'if good then selected:=array_append(selected,id);total:=total+qty;end if;','if good then selected:=array_append(selected,id);total:=total+qty;if (spec->>''hash'')::boolean and proof is null then proof:=digest;end if;end if;');
 def:=replace(def,''' Raport: identyfikatory spełniające wszystkie warunki rosnąco, oddzielone |, następnie suma jako ostatnie pole. Nie dodawaj spacji.''',''' Raport: identyfikatory spełniające wszystkie warunki rosnąco, oddzielone |, następnie suma. ''||case when (spec->>''hash'')::boolean then ''Na końcu dodaj |SHA-256 pierwszego zaakceptowanego ID. '' else '''' end||''Nie dodawaj spacji.''');
 def:=replace(def,'array_to_string(selected,''|'')||''|''||total);','array_to_string(selected,''|'')||''|''||total||case when proof is not null then ''|''||proof else '''' end);');
 execute def;
end $patch$;
do $test$
declare m int;i int;st int;x jsonb;proof text;
begin
 for m in 76..78 loop
  st:=case when m=78 then 1 else 2 end;
  for i in 1..64 loop
   x:=agc_ctf_private.forensic_evidence_case(m,'hash-proof-'||i);
   proof:=regexp_replace(x->'answers'->>st,'^.*\|','');
   if proof !~ '^[0-9a-f]{64}$' then raise exception 'Missing hash proof';end if;
  end loop;
 end loop;
end $test$;
