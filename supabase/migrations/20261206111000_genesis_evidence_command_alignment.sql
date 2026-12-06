-- Update assessment alignment; preserve standalone NICE statements without fabricated roles.
insert into agc_ctf_private.nice_statement_220 values ('K0724','Knowledge of incident response principles and practices') on conflict do nothing;
update agc_ctf_private.assessment_stage_map set element_id='K0724' where mission=83 and stage=2 and framework='nice' and element_id='K1012';
do $hint$
declare def text:=pg_get_functiondef('agc_ctf_private.agc_ctf_help(integer,text)'::regprocedure);
begin
 if strpos(def,'when 79 then (array[')=0 then raise exception 'Unexpected help implementation';end if;
 def:=replace(def,'when 79 then (array[',$new$when 82 then (array['Przelicz wszystkie czasy na przedziały UTC.','Rozróżnij ACCEPTED i BLOCKED oraz powiąż oba końce sesji.','Licz niezależne domeny, nie wiersze.','Część wspólna to max dolnych i min górnych granic.'])[lvl]
 when 83 then (array['Sprawdź strefę, numer seryjny, rodzaj i zgodę.','Odrzuć wyłączenie zasilania oraz akcję bez zatwierdzenia.','Porównaj wszystkie zaplombowane pary w limicie masy.','Sprawdź manifest, plombę, depozytariusza i podpis.'])[lvl]
 when 84 then (array['Sprawdź format, tryb RO, weryfikację i zakres.','Ułóż wyłącznie zaakceptowane fragmenty według offsetu.','Rzeczywisty SHA-256 błędnej próbki trzeba obliczyć.','Porównaj pojemność, retencję i niezależność domen.'])[lvl]
 when 79 then (array[$new$);
 execute def;
end $hint$;
