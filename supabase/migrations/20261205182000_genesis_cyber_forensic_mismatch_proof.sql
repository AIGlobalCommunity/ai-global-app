-- A mismatching manifest digest must be independently calculated, not copied.
do $patch$
declare def text:=pg_get_functiondef('agc_ctf_private.forensic_evidence_case(integer,text)'::regprocedure);
begin
 if strpos(def,'if k in (2,4) then digest:=repeat(''0'',64);end if;')=0 then raise exception 'Unexpected generator';end if;
 def:=replace(def,'if k in (2,4) then digest:=repeat(''0'',64);end if;','if k in (2,4) then if proof is null then proof:=digest;end if;digest:=repeat(''0'',64);end if;');
 def:=replace(def,'if (spec->>''hash'')::boolean and proof is null then proof:=digest;end if;','');
 def:=replace(def,'SHA-256 pierwszego zaakceptowanego ID','SHA-256 pierwszego ID z błędnym skrótem manifestu (rzeczywisty skrót pliku)');
 execute def;
end $patch$;
