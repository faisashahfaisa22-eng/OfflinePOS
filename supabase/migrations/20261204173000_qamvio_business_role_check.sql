-- Server-side role predicate for future tenant-scoped APIs.
-- The caller can only ask about their own membership; this function never
-- accepts a target user ID and grants no membership mutation capability.

create or replace function public.qamvio_has_business_role(
  p_business_id uuid,
  p_allowed_roles text[]
)
returns boolean
language sql
stable
security definer
set search_path = ''
as $$
  select
    auth.uid() is not null
    and p_business_id is not null
    and p_allowed_roles is not null
    and cardinality(p_allowed_roles) > 0
    and p_allowed_roles <@ array[
      'owner', 'admin', 'manager', 'cashier', 'accountant', 'viewer'
    ]::text[]
    and exists (
      select 1
      from public.qamvio_business_memberships membership
      where membership.business_id = p_business_id
        and membership.user_id = auth.uid()
        and membership.role = any (p_allowed_roles)
    );
$$;

revoke all on function public.qamvio_has_business_role(uuid, text[]) from public, anon;
grant execute on function public.qamvio_has_business_role(uuid, text[]) to authenticated;

comment on function public.qamvio_has_business_role(uuid, text[]) is
  'Returns whether the current Supabase Auth user has one of the allowed roles in the specified business; cannot inspect another user or mutate roles.';
