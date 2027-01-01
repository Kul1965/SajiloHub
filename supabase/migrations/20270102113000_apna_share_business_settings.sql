create table if not exists public.apna_share_business_settings (
 organization_id text primary key references public.sajilohub_organizations(id) on delete cascade,
 share_unit_face_value numeric(18,2) not null default 100 check (share_unit_face_value > 0),
 profit_distribution_method text not null default 'share_units' check (profit_distribution_method = 'share_units'),
 management_rights_enabled boolean not null default false,
 founder_capital_amount numeric(18,2) not null default 0 check (founder_capital_amount >= 0),
 founder_capital_verified boolean not null default false,
 terms_note text not null default '',
 created_by uuid not null default auth.uid(),
 updated_by uuid,
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now()
);
alter table public.apna_share_business_settings enable row level security;
drop policy if exists apna_share_settings_owner_all on public.apna_share_business_settings;
create policy apna_share_settings_owner_all on public.apna_share_business_settings
 for all to authenticated
 using (exists(select 1 from public.sajilohub_organizations o where o.id=organization_id and o.owner_id=auth.uid()))
 with check (exists(select 1 from public.sajilohub_organizations o where o.id=organization_id and o.owner_id=auth.uid()));
drop policy if exists apna_share_settings_member_read on public.apna_share_business_settings;
create policy apna_share_settings_member_read on public.apna_share_business_settings
 for select to authenticated
 using (public.is_active_apna_member_of_org(organization_id));
grant select,insert,update,delete on public.apna_share_business_settings to authenticated;
