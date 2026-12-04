do $$ declare d text:=pg_get_functiondef('agc_ctf_private.crypto_manifest(integer,text)'::regprocedure);begin
 d:=replace(d,'seed||''release''','''release=''||left(encode(h,''hex''),10)||chr(10)||''track=prod''||chr(10)');
 d:=replace(d,'seed||''staging''','''release=''||left(encode(h,''hex''),10)||chr(10)||''track=stage''||chr(10)');
 d:=replace(d,'SHA256=%s.','Plik do przeliczenia: %s.');d:=replace(d,'włącznie.'',dig,anchor','włącznie.'',''payload.txt'',anchor');
 d:=replace(d,' hints:=array', $patch$
 docs:=docs||jsonb_build_object('payload.txt','release='||left(encode(h,'hex'),10)||chr(10)||'track=prod'||chr(10));
 if m=1 then
 select jsonb_set(docs,'{03-dziennik.txt}',to_jsonb(string_agg(x,chr(10) order by (n=1) desc,md5(seed||x)))) into docs from regexp_split_to_table(docs->>'03-dziennik.txt',chr(10)) with ordinality t(x,n);
 else
 select jsonb_set(docs,'{02-manifesty.txt}',to_jsonb(string_agg(x,chr(10) order by (n=1) desc,md5(seed||x)))) into docs from regexp_split_to_table(docs->>'02-manifesty.txt',chr(10)) with ordinality t(x,n);
 end if;
 hints:=array$patch$);
 execute d;
end $$;
