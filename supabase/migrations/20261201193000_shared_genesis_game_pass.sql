do $$begin
 insert into agc_ctf_private.mode_pass(member_id,mode,expires_at)
 select member_id,'single',now()+interval '1 month' from agc_ctf_private.mode_pass where mode='campaign' and expires_at is null
 on conflict(member_id,mode) do update set expires_at=greatest(now(),agc_ctf_private.mode_pass.expires_at)+interval '1 month';
 update agc_ctf_private.mode_pass set expires_at=now() where mode='campaign' and expires_at is null;
end $$;
create or replace function public.genesis_mode_access(p_mode text,p_purchase boolean default false) returns jsonb language plpgsql security definer set search_path='' as $$
begin
 if p_mode not in ('game','campaign','single') or p_mode is null then raise exception 'Nieznany tryb';end if;
 return public.genesis_single_access(p_purchase,null);
end $$;
create or replace function agc_ctf_private.require_mode(p_mode text) returns void language plpgsql stable security definer set search_path='' as $$
begin
 if not exists(select from agc_ctf_private.mode_pass where member_id=auth.uid() and mode='single' and expires_at>now()) then raise exception 'Wymagany miesięczny dostęp do gry' using errcode='42501';end if;
end $$;