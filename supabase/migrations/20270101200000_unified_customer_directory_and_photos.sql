-- One customer directory for admin-created and self-registered customers.
create table if not exists public.sajilohub_customers (
 id text not null,
 business_id text not null references public.sajilohub_organizations(id) on delete cascade,
 user_id uuid references auth.users(id) on delete set null,
 name text not null,
 phone text not null default '',
 address text not null default '',
 photo_data text,
 source text not null default 'admin' check (source in ('admin','self')),
 created_at timestamptz not null default now(),
 updated_at timestamptz not null default now(),
 primary key (business_id,id)
);
create unique index if not exists sajilohub_customers_business_user_uidx on public.sajilohub_customers(business_id,user_id) where user_id is not null;
create index if not exists sajilohub_customers_business_phone_idx on public.sajilohub_customers(business_id,phone);
alter table public.sajilohub_customers enable row level security;
drop policy if exists sajilohub_customers_owner_all on public.sajilohub_customers;
create policy sajilohub_customers_owner_all on public.sajilohub_customers for all to authenticated using (public.sajilohub_is_org_owner(business_id)) with check (public.sajilohub_is_org_owner(business_id));
drop policy if exists sajilohub_customers_self_read on public.sajilohub_customers;
create policy sajilohub_customers_self_read on public.sajilohub_customers for select to authenticated using (user_id=auth.uid());
drop policy if exists sajilohub_customers_self_update on public.sajilohub_customers;
create policy sajilohub_customers_self_update on public.sajilohub_customers for update to authenticated using (user_id=auth.uid()) with check (user_id=auth.uid());
grant select,insert,update,delete on public.sajilohub_customers to authenticated;

create or replace function public.customer_portal_register_username(p_business_slug text,p_username text,p_name text,p_address text default '',p_phone text default '',p_photo_data text default null)
returns jsonb language plpgsql security definer set search_path=public as $$
declare bid text; u text; normalized_phone text; existing_id text;
begin
 if auth.uid() is null then raise exception 'Please sign in first'; end if;
 u:=lower(trim(coalesce(p_username,'')));
 if u !~ '^[a-z0-9][a-z0-9._-]{2,29}$' then raise exception 'Username must be 3–30 characters'; end if;
 select o.id into bid from public.sajilohub_organizations o
 where trim(both '-' from regexp_replace(lower(coalesce(o.name,'')), '[^a-z0-9]+', '-', 'g'))=lower(trim(coalesce(p_business_slug,''))) limit 1;
 if bid is null then raise exception 'Shop not found'; end if;
 normalized_phone:=regexp_replace(coalesce(p_phone,''),'[^0-9]','','g');
 select c.id into existing_id from public.sajilohub_customers c
 where c.business_id=bid and c.user_id is null and normalized_phone<>''
   and regexp_replace(c.phone,'[^0-9]','','g')=normalized_phone order by c.created_at limit 1;
 if existing_id is not null then
   update public.sajilohub_customers set user_id=auth.uid(),name=trim(p_name),address=coalesce(trim(p_address),''),
     phone=coalesce(trim(p_phone),''),photo_data=coalesce(nullif(p_photo_data,''),photo_data),source='admin',updated_at=now()
   where business_id=bid and id=existing_id;
 else
   existing_id:='cu-'||replace(auth.uid()::text,'-','');
   insert into public.sajilohub_customers(id,business_id,user_id,name,phone,address,photo_data,source)
   values(existing_id,bid,auth.uid(),trim(p_name),coalesce(trim(p_phone),''),coalesce(trim(p_address),''),nullif(p_photo_data,''),'self')
   on conflict (business_id,id) do update set name=excluded.name,phone=excluded.phone,address=excluded.address,
     photo_data=coalesce(excluded.photo_data,public.sajilohub_customers.photo_data),updated_at=now();
 end if;
 insert into public.sajilohub_customer_profiles(user_id,business_id,username,name,address)
 values(auth.uid(),bid,u,trim(p_name),coalesce(trim(p_address),''))
 on conflict(user_id,business_id) do update set username=excluded.username,name=excluded.name,address=excluded.address,updated_at=now();
 return jsonb_build_object('ok',true,'customer_id',existing_id);
end $$;
grant execute on function public.customer_portal_register_username(text,text,text,text,text,text) to authenticated;

create or replace function public.customer_portal_shop_profile(p_business_slug text)
returns jsonb language sql stable security definer set search_path=public as $$
 select jsonb_build_object('customer_id',p.user_id,'name',p.name,'address',p.address,'username',p.username,
   'phone',coalesce(c.phone,''),'photo_data',c.photo_data)
 from public.sajilohub_customer_profiles p join public.sajilohub_organizations o on o.id=p.business_id
 left join public.sajilohub_customers c on c.business_id=p.business_id and c.user_id=p.user_id
 where p.user_id=auth.uid()
 and trim(both '-' from regexp_replace(lower(coalesce(o.name,'')), '[^a-z0-9]+', '-', 'g'))=lower(trim(coalesce(p_business_slug,''))) limit 1;
$$;
grant execute on function public.customer_portal_shop_profile(text) to authenticated;
