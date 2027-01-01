create table if not exists public.sajilohub_customer_profiles (
  user_id uuid not null references auth.users(id) on delete cascade,
  business_id text not null references public.sajilohub_organizations(id) on delete cascade,
  username text not null,
  name text not null,
  address text not null default '',
  created_at timestamptz not null default now(),
  updated_at timestamptz not null default now(),
  primary key (user_id, business_id),
  unique (business_id, username)
);
alter table public.sajilohub_customer_profiles enable row level security;
drop policy if exists sajilohub_customer_profile_self_read on public.sajilohub_customer_profiles;
create policy sajilohub_customer_profile_self_read on public.sajilohub_customer_profiles for select to authenticated using (user_id = auth.uid());
create or replace function public.customer_portal_register_username(p_business_slug text,p_username text,p_name text,p_address text default '')
returns jsonb language plpgsql security definer set search_path=public as $$
declare bid text; u text;
begin
  if auth.uid() is null then raise exception 'Please sign in first'; end if;
  u:=lower(trim(coalesce(p_username,'')));
  if u !~ '^[a-z0-9][a-z0-9._-]{2,29}$' then raise exception 'Username must be 3–30 characters'; end if;
  select o.id into bid from public.sajilohub_organizations o
  where trim(both '-' from regexp_replace(lower(coalesce(o.name,'')), '[^a-z0-9]+', '-', 'g'))=lower(trim(coalesce(p_business_slug,''))) limit 1;
  if bid is null then raise exception 'Shop not found'; end if;
  insert into public.sajilohub_customer_profiles(user_id,business_id,username,name,address)
  values(auth.uid(),bid,u,trim(p_name),coalesce(trim(p_address),''))
  on conflict(user_id,business_id) do update set username=excluded.username,name=excluded.name,address=excluded.address,updated_at=now();
  return jsonb_build_object('ok',true);
end $$;
grant execute on function public.customer_portal_register_username(text,text,text,text) to authenticated;
create or replace function public.customer_portal_shop_profile(p_business_slug text)
returns jsonb language sql stable security definer set search_path=public as $$
  select jsonb_build_object('name',p.name,'address',p.address,'username',p.username)
  from public.sajilohub_customer_profiles p
  join public.sajilohub_organizations o on o.id=p.business_id
  where p.user_id=auth.uid()
    and trim(both '-' from regexp_replace(lower(coalesce(o.name,'')), '[^a-z0-9]+', '-', 'g'))=lower(trim(coalesce(p_business_slug,'')))
  limit 1;
$$;
grant execute on function public.customer_portal_shop_profile(text) to authenticated;
