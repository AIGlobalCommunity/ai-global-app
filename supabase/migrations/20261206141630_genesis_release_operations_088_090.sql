-- Release the three audited decision laboratories to participants.
do $activate$
begin
 if (select count(*) from agc_ctf_private.operation_catalog where mission between 88 and 90) <> 3 then
   raise exception 'OP088–OP090 are not fully installed';
 end if;
 if not exists (select 1 from agc_ctf_private.operation_catalog where mission=87 and ready) then
   raise exception 'OP087 is not active';
 end if;
 update agc_ctf_private.operation_catalog set ready=true where mission between 88 and 90 and not ready;
end $activate$;
