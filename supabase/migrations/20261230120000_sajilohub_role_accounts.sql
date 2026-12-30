-- SajiloHub role-account foundation
create table if not exists public.sajilohub_user_accounts (
 user_id uuid primary key references auth.users(id) on delete cascade,
 organization_id text not null references public.sajilohub_organizations(id) on delete cascade,
 username text not null,
 display_name text not null default '',
 role text not null check (role in ('customer','staff','shopkeeper','marketing_manager','delivery_boy')),
 assigned_shops text[] not null default '{}',
 is_active boolean not null default true,
 created_by uuid not null references auth.users(id),
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 unique (organization_id, username)
);
create index if not exists sajilohub_user_accounts_org_role_idx
 on public.sajilohub_user_accounts(organization_id, role);
alter table public.sajilohub_user_accounts enable row level security;
revoke all on public.sajilohub_user_accounts from anon, authenticated;
