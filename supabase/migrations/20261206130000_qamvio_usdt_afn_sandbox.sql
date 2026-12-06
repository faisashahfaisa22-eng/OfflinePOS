-- Extend the existing mock-only transaction table for USDT/AFN test exchange.
-- This does not create a wallet, balance, settlement, or provider integration.
alter table public.qamvio_pay_mock_transactions
  drop constraint if exists qamvio_pay_mock_transactions_currency_check;
alter table public.qamvio_pay_mock_transactions
  add constraint qamvio_pay_mock_transactions_currency_check
  check (currency in ('AFN', 'USD', 'USDT'));

alter table public.qamvio_pay_mock_transactions
  add column if not exists trade_side text not null default 'payment',
  add column if not exists afn_rate_minor bigint;

alter table public.qamvio_pay_mock_transactions
  drop constraint if exists qamvio_pay_mock_transactions_trade_side_check;
alter table public.qamvio_pay_mock_transactions
  add constraint qamvio_pay_mock_transactions_trade_side_check
  check (
    (currency = 'USDT' and trade_side in ('buy', 'sell')
      and afn_rate_minor is not null and afn_rate_minor > 0 and afn_rate_minor <= 100000000)
    or
    (currency in ('AFN', 'USD') and trade_side = 'payment' and afn_rate_minor is null)
  );
