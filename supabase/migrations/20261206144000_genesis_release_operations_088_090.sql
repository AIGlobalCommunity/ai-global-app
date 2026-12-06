-- Replay the production publication after all OP082–090 definitions exist.
-- OP082–087 were already active on production before the OP088–090 release.
do $activate$
begin
 if (select count(*) from agc_ctf_private.operation_catalog where mission between 82 and 90) <> 9 then
   raise exception 'OP082–OP090 are not fully installed';
 end if;
 if not exists (select 1 from agc_ctf_private.operation_catalog where mission=81 and ready) then
   raise exception 'OP081 is not active';
 end if;
 update agc_ctf_private.operation_catalog set ready=true where mission between 82 and 90 and not ready;
end $activate$;
