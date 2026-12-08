-- Atomically reserve a HesabPay sandbox idempotency key before contacting the provider.
-- A pending reservation prevents concurrent requests from creating duplicate provider sessions.
alter table public.qamvio_hesabpay_sandbox_sessions
  drop constraint if exists qamvio_hesabpay_sandbox_sessions_status_check;

alter table public.qamvio_hesabpay_sandbox_sessions
  add constraint qamvio_hesabpay_sandbox_sessions_status_check
  check (status in ('pending', 'session_created', 'expired', 'failed'));

create or replace function public.qamvio_claim_hesabpay_sandbox_session(
  p_user_id uuid,
  p_order_reference text,
  p_idempotency_key_hash text,
  p_request_hash text,
  p_amount_minor bigint
)
returns boolean
language plpgsql
security definer
set search_path = public, pg_temp
as $$
declare
  inserted_count integer;
begin
  if p_user_id is null
     or p_order_reference is null
     or p_idempotency_key_hash is null
     or p_request_hash is null
     or p_amount_minor <= 0
     or p_amount_minor > 99999999 then
    raise exception 'invalid reservation arguments';
  end if;

  insert into public.qamvio_hesabpay_sandbox_sessions (
    user_id, order_reference, idempotency_key_hash, request_hash,
    provider_session_id, checkout_url, amount_minor, currency,
    status, expires_at, test_only
  ) values (
    p_user_id, p_order_reference, p_idempotency_key_hash, p_request_hash,
    'PENDING:' || p_order_reference, 'https://hesab.com/pending',
    p_amount_minor, 'AFN', 'pending', now() + interval '2 minutes', true
  )
  on conflict (user_id, idempotency_key_hash) do nothing;

  get diagnostics inserted_count = row_count;
  return inserted_count = 1;
end;
$$;

revoke all on function public.qamvio_claim_hesabpay_sandbox_session(uuid, text, text, text, bigint) from public, anon, authenticated;
grant execute on function public.qamvio_claim_hesabpay_sandbox_session(uuid, text, text, text, bigint) to service_role;
