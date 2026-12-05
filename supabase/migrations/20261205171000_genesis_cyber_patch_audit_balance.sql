-- Balance successful/unsuccessful release decisions before activation.
do $patch$
declare def text:=pg_get_functiondef('agc_ctf_private.patch_audit_case(integer,text)'::regprocedure);
begin
 if strpos(def,$a$ids[i]=pair_b and get_byte(h,3)%2=1$a$)=0 then raise exception 'Unexpected generator version';end if;
 def:=replace(def,$a$ids[i]=pair_b and get_byte(h,3)%2=1$a$,$a$ids[i]=pair_b and get_byte(h,3)%2=1 and get_byte(h,4)%4=0$a$);
 def:=replace(def,$a$ids[i]=pair_a and get_byte(h,4)%2=1$a$,$a$ids[i]=pair_a and get_byte(h,3)%2=1 and get_byte(h,4)%4=1$a$);
 def:=replace(def,$a$ids[i]=pair_b and get_byte(h,5)%2=1$a$,$a$ids[i]=pair_b and get_byte(h,3)%2=1 and get_byte(h,4)%4=2$a$);
 def:=replace(def,$a$ids[i]=pair_a and get_byte(h,6)%2=1$a$,$a$ids[i]=pair_a and get_byte(h,3)%2=1 and get_byte(h,4)%4=3$a$);
 execute def;
end $patch$;
do $test$
declare n int;
begin
 select count(*) into n from generate_series(1,128) i
 where split_part(agc_ctf_private.patch_audit_case(74,'balance-test-'||i)->'answers'->>2,'|',4)='RELEASE';
 if n not between 40 and 88 then raise exception 'Unbalanced patch acceptance decision: %',n;end if;
end $test$;
