begin;
do $test_receipts$
declare i int; p jsonb; board jsonb; packet jsonb; row_text text; cols text[]; expected_hex text; actual_hex text; expected_answer text; accepted_id text; eligible int; accept_count int:=0; hold_count int:=0; decoy_count int:=0;
begin
 for i in 1..256 loop
  p:=agc_ctf_private.field_sim_case(93,'receipt-proof-'||i);
  packet:=p->'stage4';
  board:=(packet->>'/evidence/field-4.json')::jsonb;
  expected_hex:=substr(packet->>'/evidence/disk-sample.hex',(board->>'offset')::int*2+1,(board->>'length')::int*2);
  eligible:=0;accepted_id:=null;
  for row_text in select value from regexp_split_to_table(packet->>'/evidence/export-receipts.csv',chr(10)) with ordinality as x(value,n) where n>1 loop
   cols:=string_to_array(row_text,',');
   actual_hex:=packet->>('/evidence/'||cols[6]);
   if cols[2]<>board->>'offset' and encode(sha256(convert_to(actual_hex,'UTF8')),'hex')=cols[5] then decoy_count:=decoy_count+1;end if;
   if cols[2]=board->>'offset' and cols[3]=board->>'length' and cols[4]='SIGNED' and actual_hex=expected_hex and encode(sha256(convert_to(actual_hex,'UTF8')),'hex')=cols[5] then
    eligible:=eligible+1;accepted_id:=cols[1];
   end if;
  end loop;
  if eligible>1 or packet->>'/evidence/export-receipts.csv' is null then raise exception 'OP093 acceptance data %',i;end if;
  if eligible=1 then accept_count:=accept_count+1;else hold_count:=hold_count+1;end if;
  expected_answer:=(board->>'case')||'|'||case when eligible=1 then 'ACCEPT|'||accepted_id else 'HOLD|NONE' end||'|'||expected_hex;
  if expected_answer is distinct from p->'answers'->>3 then raise exception 'OP093 grading %',i;end if;
  if (p->'files'||p->'stage2'||p->'stage3') ? '/evidence/export-receipts.csv' then raise exception 'OP093 early receipt file';end if;
 end loop;
 if accept_count=0 or hold_count=0 or decoy_count<>256 then raise exception 'OP093 insufficient scenario diversity';end if;
end $test_receipts$;
rollback;
