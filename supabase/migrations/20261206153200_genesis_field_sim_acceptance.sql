-- Strengthen the scope and risk decisions before publication.
do $quality$
declare current_def text; revised text;
begin
 current_def:=pg_get_functiondef('agc_ctf_private.field_sim_case(integer,text)'::regprocedure);
 if strpos(current_def,$check$'asset',case when k<=4 then 'INC-'||tag else 'OTHER' end$check$)>0
    and strpos(current_def,'into strict best,risk')>0
    and strpos(current_def,'case when c%2=0 then 1 else 1+a%2 end')>0
    and strpos(current_def,'case when c%2=1 then 1 else 1+b%2 end')>0 then return;end if;
 revised:=replace(current_def,$from$'asset',case when k<=3 then 'INC-'||tag else 'OTHER' end$from$,$to$'asset',case when k<=4 then 'INC-'||tag else 'OTHER' end$to$);
 if revised=current_def then raise exception 'OP091 scope layout changed'; end if;
 current_def:=revised;
 revised:=replace(current_def,$from$'name','Kontrola A','likelihood',1,'impact',v,'cost',4+a%7$from$,$to$'name','Kontrola A','likelihood',case when c%2=0 then 1 else 1+a%2 end,'impact',v,'cost',4+a%7$to$);
 if revised=current_def then raise exception 'OP092 control A changed'; end if;
 current_def:=revised;
 revised:=replace(current_def,$from$'name','Kontrola B','likelihood',u,'impact',1,'cost',4+b%7$from$,$to$'name','Kontrola B','likelihood',u,'impact',case when c%2=1 then 1 else 1+b%2 end,'cost',4+b%7$to$);
 if revised=current_def then raise exception 'OP092 control B changed'; end if;
 current_def:=revised;
 revised:=replace(current_def,$from$if 4+a%7 <= 4+b%7 then ans:=ids[6]||'|'||ids[1]||'|'||v||'|RECOMMEND';else ans:=ids[6]||'|'||ids[2]||'|'||u||'|RECOMMEND';end if;$from$,$to$
  select t.ordinality::int, ((t.item->>'likelihood')::int * (t.item->>'impact')::int)
    into strict best,risk
  from jsonb_array_elements(cards) with ordinality as t(item,ordinality)
  where (t.item->>'likelihood')::int * (t.item->>'impact')::int <= limit_
  order by (t.item->>'cost')::int,t.item->>'id' limit 1;
  ans:=ids[6]||'|'||ids[best]||'|'||risk||'|RECOMMEND';$to$);
 if revised=current_def then raise exception 'OP092 grading logic changed'; end if;
 execute revised;
end $quality$;
do $activate$
begin
 if (select count(*) from agc_ctf_private.operation_catalog where mission between 91 and 93)<>3
    or not exists(select 1 from agc_ctf_private.operation_catalog where mission=90 and ready) then
   raise exception 'OP091–093 release prerequisites missing';
 end if;
 update agc_ctf_private.operation_catalog set ready=true where mission between 91 and 93 and not ready;
end $activate$;
