-- QAMVIO business tenancy and server-enforced membership foundation.
-- This migration does not enable payment processing or move money.

create table if not exists public.qamvio_businesses (
  id uuid primary key default gen_random_uuid(),
  name text not null check (char_length(btrim(name)) between 2 and 120),
  created_by uuid not null references auth.users(id) on delete restrict,
  created_at timestamptz not null default now()
);

create table if not exists public.qamvio_business_memberships (
  id uuid primary key default gen_random_uuid(),
  business_id uuid not null references public.qamvio_businesses(id) on delete cascade,
  user_id uuid not null references auth.users(id) on delete cascade,
  role text not null check (
    role in ('owner', 'admin', 'manager', 'cashier', 'accountant', 'viewer')
  ),
  created_at timestamptz not null default now(),
  unique (business_id, user_id)
);

create index if not exists qamvio_business_memberships_user_idx
  on public.qamvio_business_memberships (user_id, business_id);

create index if not exists qamvio_business_memberships_business_role_idx
  on public.qamvio_business_memberships (business_id, role);

alter table public.qamvio_businesses enable row level security;
alter table public.qamvio_business_memberships enable row level security;

-- Memberships are readable only by the member themselves.
drop policy if exists qamvio_memberships_select_self
  on public.qamvio_business_memberships;
create policy qamvio_memberships_select_self
  on public.qamvio_business_memberships
  for select to authenticated
  using (user_id = auth.uid());

-- A business is visible only to users with an active membership row.
drop policy if exists qamvio_businesses_select_member
  on public.qamvio_businesses;
create policy qamvio_businesses_select_member
  on public.qamvio_businesses
  for select to authenticated
  using (
    exists (
      select 1
      from public.qamvio_business_memberships membership
      where membership.business_id = qamvio_businesses.id
        and membership.user_id = auth.uid()
    )
  );

-- No direct client writes to either table. In particular, clients cannot
-- self-assign owner/admin roles or add themselves to an existing business.
revoke all on public.qamvio_businesses from anon, authenticated;
revoke all on public.qamvio_business_memberships from anon, authenticated;
grant select on public.qamvio_businesses to authenticated;
grant select on public.qamvio_business_memberships to authenticated;

-- The only initial membership path atomically creates a business and its
-- first owner. Future invitations/role changes must use audited server-side
-- functions with explicit owner/admin authorization.
create or replace function public.qamvio_create_business(p_name text)
returns uuid
language plpgsql
security definer
set search_path = ''
as $$
declare
  v_user_id uuid := auth.uid();
  v_business_id uuid;
  v_name text := btrim(coalesce(p_name, ''));
begin
  if v_user_id is null then
    raise exception 'Authentication required' using errcode = '28000';
  end if;

  if char_length(v_name) < 2 or char_length(v_name) > 120 then
    raise exception 'Business name must be between 2 and 120 characters'
      using errcode = '22023';
  end if;

  insert into public.qamvio_businesses (name, created_by)
  values (v_name, v_user_id)
  returning id into v_business_id;

  insert into public.qamvio_business_memberships (business_id, user_id, role)
  values (v_business_id, v_user_id, 'owner');

  return v_business_id;
end;
$$;

revoke all on function public.qamvio_create_business(text) from public, anon;
grant execute on function public.qamvio_create_business(text) to authenticated;

comment on table public.qamvio_businesses is
  'QAMVIO tenant/business records; visible only to authenticated members.';
comment on table public.qamvio_business_memberships is
  'Server-enforced business membership and role assignments; client writes are prohibited.';
comment on function public.qamvio_create_business(text) is
  'Atomically creates a QAMVIO business and assigns the caller as its first owner.';
