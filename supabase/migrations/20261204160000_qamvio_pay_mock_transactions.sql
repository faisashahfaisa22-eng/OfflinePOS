-- QAMVIO Pay mock-only durable transaction records.
-- These rows are synthetic test metadata, never money, balances, or settlement.

create table if not exists public.qamvio_pay_mock_transactions (
  id uuid primary key default gen_random_uuid(),
  user_id uuid not null references auth.users(id) on delete cascade,
  transaction_id text not null unique,
  idempotency_key_hash text not null,
  request_hash text not null,
  amount_minor bigint not null check (amount_minor > 0 and amount_minor <= 99999999),
  currency text not null check (currency in ('AFN', 'USD')),
  status text not null default 'awaiting_confirmation'
    check (status in ('awaiting_confirmation')),
  test_only boolean not null default true check (test_only = true),
  created_at timestamptz not null default now(),
  unique (user_id, idempotency_key_hash)
);

create index if not exists qamvio_pay_mock_transactions_user_created_idx
  on public.qamvio_pay_mock_transactions (user_id, created_at desc);

alter table public.qamvio_pay_mock_transactions enable row level security;

revoke all on public.qamvio_pay_mock_transactions from anon, authenticated;
grant select, insert on public.qamvio_pay_mock_transactions to authenticated;

drop policy if exists qamvio_pay_mock_select_own
  on public.qamvio_pay_mock_transactions;
create policy qamvio_pay_mock_select_own
  on public.qamvio_pay_mock_transactions
  for select to authenticated
  using (auth.uid() = user_id);

drop policy if exists qamvio_pay_mock_insert_own
  on public.qamvio_pay_mock_transactions;
create policy qamvio_pay_mock_insert_own
  on public.qamvio_pay_mock_transactions
  for insert to authenticated
  with check (auth.uid() = user_id and test_only = true);

-- No update/delete policy: clients cannot change status or erase test history.
