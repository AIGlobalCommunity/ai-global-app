create table agc_ctf_private.integrity_variant_key(id boolean primary key check(id),seed uuid not null default gen_random_uuid());
alter table agc_ctf_private.integrity_variant_key enable row level security;
revoke all on agc_ctf_private.integrity_variant_key from public,anon,authenticated;
insert into agc_ctf_private.integrity_variant_key(id) values(true);
alter function agc_ctf_private.genesis_single_cases() rename to binary_case_templates;
create function agc_ctf_private.genesis_single_cases() returns jsonb language plpgsql security definer set search_path='' as $$
declare src jsonb:=agc_ctf_private.binary_case_templates(); digest bytea; size int; missed int; release text; object_id text; prefix text; alternate jsonb;
begin
 select sha256(convert_to(seed::text||':'||auth.uid()::text,'UTF8')) into strict digest from agc_ctf_private.integrity_variant_key;
 size:=256+16*get_byte(digest,0); missed:=1+get_byte(digest,1)%64;
 src:=jsonb_set(src,'{0}',replace(replace(replace(replace((src->0)::text,'512 B','@ROW@'),'480 B',(size-missed)||' B'),'@ROW@',size||' B'),'D-17','D-'||substr(encode(digest,'hex'),1,6))::jsonb);
 release:='RC-'||upper(substr(encode(digest,'hex'),7,6));
 alternate:=replace((src->1)::text,'RC2',release)::jsonb;
 if get_byte(digest,4)%2=1 then
  alternate:=alternate||jsonb_build_object('artifact',format(E'Wydanie %s. Wymogi: PIE, niewykonywalny stos, pełne RELRO.\nTyp ELF: PIE executable\nGNU_STACK: RWE\nGNU_RELRO: obecny\nBIND_NOW: aktywne',release),
  'questions',jsonb_build_array(jsonb_build_array('Które pole wskazuje naruszenie w tym wydaniu?','GNU_STACK','BIND_NOW','Typ ELF'),jsonb_build_array('Który wymóg pozostaje niespełniony?','Pełne RELRO','PIE','Niewykonywalny stos'),jsonb_build_array('Co sprawdzisz przed zamknięciem zgłoszenia?','Datę publikacji','Brak flagi E w GNU_STACK i pozostałe wymogi w finalnym pliku','Nazwę pakietu')),
  'answers','[0,2,1]'::jsonb,'hint','Sprawdź flagi uprawnień segmentu stosu. Wymogi z polityki muszą być spełnione jednocześnie.',
  'review','RWE wskazuje wykonywalny stos. PIE, segment RELRO i natychmiastowe wiązanie spełniają pozostałe wymogi. Odbiór wymaga ponownego odczytu metadanych finalnego pliku.');
 end if;
 src:=jsonb_set(src,'{1}',alternate);object_id:='D'||(100+get_byte(digest,7));prefix:=format('14:%s:%s',lpad((get_byte(digest,8)%60)::text,2,'0'),lpad((get_byte(digest,9)%60)::text,2,'0'));
 return jsonb_set(src,'{2}',replace(replace((src->2)::text,'D42',object_id),'14:21:05',prefix)::jsonb);
end $$;
revoke all on function agc_ctf_private.genesis_single_cases() from public,anon,authenticated;
-- SQL/PLpgSQL bodies call the private function by name, keeping all grading on the same variant.
