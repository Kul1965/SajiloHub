-- Customer storefront catalog, orders, delivery status, chat, and reviews.
create or replace function public.customer_portal_shop_profile(p_business_slug text)
returns jsonb language sql stable security definer set search_path=public as $$
  select jsonb_build_object('customer_id',p.user_id,'name',p.name,'address',p.address,'username',p.username)
  from public.sajilohub_customer_profiles p join public.sajilohub_organizations o on o.id=p.business_id
  where p.user_id=auth.uid()
    and trim(both '-' from regexp_replace(lower(coalesce(o.name,'')), '[^a-z0-9]+', '-', 'g'))=lower(trim(coalesce(p_business_slug,''))) limit 1;
$$;
grant execute on function public.customer_portal_shop_profile(text) to authenticated;

create or replace function public.get_storefront_catalog(p_slug text)
returns jsonb language sql stable security definer set search_path=public as $$
  select jsonb_build_object('products',coalesce(jsonb_agg(jsonb_build_object(
    'id',p.id,'name',p.name,'category',p.category,'selling_price',p.price,
    'available_stock',p.stock,'image_path',case when p.image_data like 'http%' then p.image_data else null end
  ) order by p.name),'[]'::jsonb),'categories','[]'::jsonb)
  from public.sajilohub_retail_products p join public.sajilohub_organizations o on o.id=p.business_id
  where trim(both '-' from regexp_replace(lower(coalesce(o.name,'')), '[^a-z0-9]+', '-', 'g'))=lower(trim(coalesce(p_slug,'')))
    and coalesce(p.stock,0)>0;
$$;
grant execute on function public.get_storefront_catalog(text) to anon,authenticated;

create or replace function public.customer_portal_my_deliveries(p_business_slug text)
returns setof jsonb language sql stable security definer set search_path=public as $$
  select jsonb_build_object('job_id',o.id,'invoice_number',o.order_number,
    'status',case when o.status='on_the_way' then 'out_for_delivery' else o.status end,
    'created_at',o.created_at,'delivery_address',o.delivery_address,
    'delivery_person',coalesce(a.display_name,''),'otp_verified_at',o.delivered_at)
  from public.sajilohub_orders o join public.sajilohub_organizations org on org.id=o.organization_id
  left join public.sajilohub_user_accounts a on a.user_id=o.assigned_delivery_user_id and a.organization_id=o.organization_id
  where o.customer_user_id=auth.uid()
    and trim(both '-' from regexp_replace(lower(coalesce(org.name,'')), '[^a-z0-9]+', '-', 'g'))=lower(trim(coalesce(p_business_slug,'')))
  order by o.created_at desc;
$$;
grant execute on function public.customer_portal_my_deliveries(text) to authenticated;

create or replace function public.create_online_store_order(
 p_business_slug text,p_items jsonb,p_delivery_address text,p_payment_method text,p_order_note text default '',p_customer_phone text default ''
) returns jsonb language plpgsql security definer set search_path=public as $$
declare bid text; cust record; item jsonb; prod public.sajilohub_retail_products%rowtype;
  v_oid uuid; v_inv text; v_qty numeric; v_subtotal numeric:=0; v_line numeric;
begin
 if auth.uid() is null then raise exception 'Please sign in first'; end if;
 select o.id into bid from public.sajilohub_organizations o
 where trim(both '-' from regexp_replace(lower(coalesce(o.name,'')), '[^a-z0-9]+', '-', 'g'))=lower(trim(coalesce(p_business_slug,''))) limit 1;
 if bid is null then raise exception 'Shop not found'; end if;
 select * into cust from public.sajilohub_customer_profiles where user_id=auth.uid() and business_id=bid;
 if not found then raise exception 'Customer profile not found'; end if;
 if length(trim(coalesce(p_delivery_address,'')))<5 then raise exception 'Enter delivery address'; end if;
 if jsonb_typeof(p_items)<>'array' or jsonb_array_length(p_items)=0 then raise exception 'Cart is empty'; end if;
 v_inv:='WEB-'||to_char(now(),'YYMMDD')||'-'||upper(substr(replace(gen_random_uuid()::text,'-',''),1,6));
 insert into public.sajilohub_orders(organization_id,order_number,source,customer_user_id,customer_name,customer_phone,delivery_address,status,payment_status,subtotal,discount,tax,total,created_by)
 values(bid,v_inv,'online',auth.uid(),cust.name,coalesce(p_customer_phone,''),trim(p_delivery_address),'new','pending',0,0,0,0,auth.uid())
 returning id into v_oid;
 for item in select * from jsonb_array_elements(p_items) loop
   select * into prod from public.sajilohub_retail_products where id=(item->>'product_id') and business_id=bid;
   if not found then raise exception 'Product not found'; end if;
   v_qty:=greatest(1,coalesce((item->>'quantity')::numeric,1));
   if coalesce(prod.stock,0)<v_qty then raise exception 'Insufficient stock for %',prod.name; end if;
   v_line:=v_qty*coalesce(prod.price,0); v_subtotal:=v_subtotal+v_line;
   insert into public.sajilohub_order_items(order_id,product_record_id,product_name,sku,quantity,unit_price,line_total)
   values(v_oid,prod.id,prod.name,prod.sku,v_qty,prod.price,v_line);
 end loop;
 update public.sajilohub_orders set subtotal=v_subtotal,total=v_subtotal where id=v_oid;
 return jsonb_build_object('order_id',v_oid,'invoice_number',v_inv,'total',v_subtotal);
end $$;
grant execute on function public.create_online_store_order(text,jsonb,text,text,text,text) to authenticated;

create table if not exists public.customer_conversations (
 id uuid primary key default gen_random_uuid(),
 business_id text not null references public.sajilohub_organizations(id) on delete cascade,
 customer_id uuid not null references auth.users(id) on delete cascade,
 customer_user_id uuid not null references auth.users(id) on delete cascade,
 customer_name text not null default '',
 subject text not null default 'Customer message',
 status text not null default 'open',
 last_message_at timestamptz not null default now(),
 created_at timestamptz not null default now()
);
create table if not exists public.customer_messages (
 id uuid primary key default gen_random_uuid(),
 conversation_id uuid not null references public.customer_conversations(id) on delete cascade,
 sender_id uuid references auth.users(id) on delete set null,
 body text not null,
 message_type text not null default 'text',
 created_at timestamptz not null default now()
);
alter table public.customer_conversations enable row level security;
alter table public.customer_messages enable row level security;
drop policy if exists customer_conversations_member_access on public.customer_conversations;
create policy customer_conversations_member_access on public.customer_conversations for all to authenticated
using (customer_user_id=auth.uid() or public.sajilohub_is_org_owner(business_id) or public.sajilohub_has_org_role(business_id,array['staff','shopkeeper']))
with check (customer_user_id=auth.uid() or public.sajilohub_is_org_owner(business_id) or public.sajilohub_has_org_role(business_id,array['staff','shopkeeper']));
drop policy if exists customer_messages_member_access on public.customer_messages;
create policy customer_messages_member_access on public.customer_messages for all to authenticated
using (exists(select 1 from public.customer_conversations c where c.id=conversation_id and (c.customer_user_id=auth.uid() or public.sajilohub_is_org_owner(c.business_id) or public.sajilohub_has_org_role(c.business_id,array['staff','shopkeeper']))))
with check (exists(select 1 from public.customer_conversations c where c.id=conversation_id and (c.customer_user_id=auth.uid() or public.sajilohub_is_org_owner(c.business_id) or public.sajilohub_has_org_role(c.business_id,array['staff','shopkeeper']))));
grant select,insert,update,delete on public.customer_conversations,public.customer_messages to authenticated;
create index if not exists customer_conversations_customer_idx on public.customer_conversations(customer_user_id,business_id,last_message_at desc);
create index if not exists customer_messages_conversation_idx on public.customer_messages(conversation_id,created_at);

create table if not exists public.storefront_reviews (
 id uuid primary key default gen_random_uuid(),
 business_id text not null references public.sajilohub_organizations(id) on delete cascade,
 customer_id uuid not null references auth.users(id) on delete cascade,
 customer_name text not null default '',
 rating integer not null check (rating between 1 and 5),
 review text not null default '',
 created_at timestamptz not null default now()
);
alter table public.storefront_reviews enable row level security;
drop policy if exists storefront_reviews_customer_insert on public.storefront_reviews;
create policy storefront_reviews_customer_insert on public.storefront_reviews for insert to authenticated
with check (customer_id=auth.uid() and exists(select 1 from public.sajilohub_customer_profiles p where p.user_id=auth.uid() and p.business_id=storefront_reviews.business_id));
drop policy if exists storefront_reviews_customer_read on public.storefront_reviews;
create policy storefront_reviews_customer_read on public.storefront_reviews for select to authenticated
using (customer_id=auth.uid() or public.sajilohub_is_org_owner(business_id) or public.sajilohub_has_org_role(business_id,array['staff','shopkeeper']));
grant select,insert on public.storefront_reviews to authenticated;
