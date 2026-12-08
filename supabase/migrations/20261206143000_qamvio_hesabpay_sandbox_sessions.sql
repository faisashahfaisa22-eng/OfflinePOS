-- Server-only records for HesabPay sandbox checkout sessions.
-- No payment confirmation, customer balance, or settlement is recorded here.
create table if not exists public.qamvio_hesabpay_sandbox_sessions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  order_reference text not null unique,
  idempotency_key_hash text not null,
  request_hash text not null,
  provider_session_id text not null unique,
  checkout_url text not null,
  amount_minor bigint not null check (amount_minor > 0 and amount_minor <= 99999999),
  currency text not null default 'AFN' check (currency = 'AFN'),
  status text not null default 'session_created' check (status in ('session_created', 'expired')),
  expires_at timestamptz not null,
  test_only boolean not null default true check (test_only = true),
  created_at timestamptz not null default now(),
  unique (user_id, idempotency_key_hash)
);
alter table public.qamvio_hesabpay_sandbox_sessions enable row level security;
-- Mobile clients cannot read/write provider session URLs or references.
-- The JWT-verified Edge Function uses service_role only after auth.getUser().
revoke all on table public.qamvio_hesabpay_sandbox_sessions from anon, authenticated;
grant all on table public.qamvio_hesabpay_sandbox_sessions to service_role;
