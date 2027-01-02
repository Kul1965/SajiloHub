alter table public.sajilohub_orders
 add column if not exists order_group_id uuid,
 add column if not exists payment_method text not null default 'cash',
 add column if not exists order_note text not null default '',
 add column if not exists commission_percent numeric(5,2) not null default 0,
 add column if not exists commission_amount numeric(14,2) not null default 0;
create index if not exists sajilohub_orders_group_idx on public.sajilohub_orders(order_group_id);
create table if not exists public.sajilohub_business_commission_settings(
 organization_id text primary key references public.sajilohub_organizations(id) on delete cascade,
 commission_percent numeric(5,2) not null default 0 check(commission_percent>=0 and commission_percent<=100),
 updated_by uuid references auth.users(id) on delete set null,
 updated_at timestamptz not null default now()
);
alter table public.sajilohub_business_commission_settings enable row level security;
drop policy if exists sajilohub_commission_owner_all on public.sajilohub_business_commission_settings;
create policy sajilohub_commission_owner_all on public.sajilohub_business_commission_settings
 for all to authenticated using(public.sajilohub_is_org_owner(organization_id))
 with check(public.sajilohub_is_org_owner(organization_id));
grant select,insert,update,delete on public.sajilohub_business_commission_settings to authenticated;
create or replace function public.get_storefront_catalog_all()
returns jsonb language sql stable security definer set search_path=public as $$
 select jsonb_build_object('products',coalesce(jsonb_agg(jsonb_build_object(
  'id',p.id,'business_id',p.business_id,'business_name',o.name,
  'business_slug',trim(both '-' from regexp_replace(lower(coalesce(o.name,'')),'[^a-z0-9]+','-','g')),
  'name',p.name,'category',p.category,'description',coalesce(p.description,''),
  'selling_price',p.price,'available_stock',p.stock,
  'image_path',case when p.image_data like 'http%' or p.image_data like 'data:image/%' then p.image_data else null end,
  'review_count',coalesce(rv.review_count,0),'average_rating',coalesce(rv.average_rating,0)
 ) order by o.name,p.name),'[]'::jsonb),'categories','[]'::jsonb)
 from public.sajilohub_retail_products p join public.sajilohub_organizations o on o.id=p.business_id
 left join lateral(select count(*)::integer as review_count,coalesce(avg(r.rating),0)::numeric(4,2) as average_rating from public.storefront_reviews r where r.business_id=p.business_id) rv on true
 where coalesce(p.stock,0)>0;
$$;
grant execute on function public.get_storefront_catalog_all() to anon,authenticated;
create or replace function public.customer_portal_ensure_business_profile_id(p_business_id text)
returns jsonb language plpgsql security definer set search_path=public as $$
declare v_name text;v_slug text;
begin
 if auth.uid() is null then raise exception 'Please sign in first';end if;
 select name into v_name from public.sajilohub_organizations where id=p_business_id;
 if v_name is null then raise exception 'Business not found';end if;
 v_slug:=trim(both '-' from regexp_replace(lower(v_name),'[^a-z0-9]+','-','g'));
 return public.customer_portal_ensure_business_profile(v_slug);
end;
$$;
grant execute on function public.customer_portal_ensure_business_profile_id(text) to authenticated;
create or replace function public.create_multi_business_store_order(p_items jsonb,p_delivery_address text,p_payment_method text,p_order_note text default '',p_customer_phone text default '')
returns jsonb language plpgsql security definer set search_path=public as $$
declare v_group uuid:=gen_random_uuid();v_invoice text;v_business text;v_business_name text;v_order uuid;v_customer public.sajilohub_customer_profiles%rowtype;v_item jsonb;v_product public.sajilohub_retail_products%rowtype;v_qty numeric;v_line numeric;v_subtotal numeric;v_total numeric:=0;v_percent numeric;v_commission numeric;v_orders jsonb:='[]'::jsonb;
begin
 if auth.uid() is null then raise exception 'Please sign in first';end if;
 if length(trim(coalesce(p_delivery_address,'')))<5 then raise exception 'Enter delivery address';end if;
 if jsonb_typeof(p_items)<>'array' or jsonb_array_length(p_items)=0 then raise exception 'Cart is empty';end if;
 v_invoice:='WEB-'||to_char(now(),'YYMMDD')||'-'||upper(substr(replace(gen_random_uuid()::text,'-',''),1,6));
 for v_business in select distinct value->>'business_id' from jsonb_array_elements(p_items) as value loop
  if v_business is null or v_business='' then raise exception 'Cart item is missing its business';end if;
  perform public.customer_portal_ensure_business_profile_id(v_business);
  select * into v_customer from public.sajilohub_customer_profiles where user_id=auth.uid() and business_id=v_business;
  if not found then raise exception 'Customer profile could not be linked to a business';end if;
  select name into v_business_name from public.sajilohub_organizations where id=v_business;
  select coalesce(commission_percent,0) into v_percent from public.sajilohub_business_commission_settings where organization_id=v_business;
  v_percent:=coalesce(v_percent,0);v_subtotal:=0;
  insert into public.sajilohub_orders(organization_id,order_number,order_group_id,source,customer_user_id,customer_name,customer_phone,delivery_address,status,payment_status,payment_method,order_note,subtotal,discount,tax,total,commission_percent,commission_amount,created_by)
  values(v_business,v_invoice,v_group,'online',auth.uid(),v_customer.name,coalesce(p_customer_phone,''),trim(p_delivery_address),'new','pending',coalesce(nullif(p_payment_method,''),'cash'),coalesce(p_order_note,''),0,0,0,0,v_percent,0,auth.uid()) returning id into v_order;
  for v_item in select value from jsonb_array_elements(p_items) as value where value->>'business_id'=v_business loop
   select * into v_product from public.sajilohub_retail_products where id=v_item->>'product_id' and business_id=v_business for update;
   if not found then raise exception 'Product not found in %',v_business_name;end if;
   v_qty:=coalesce((v_item->>'quantity')::numeric,0);
   if v_qty<=0 then raise exception 'Invalid quantity for %',v_product.name;end if;
   if coalesce(v_product.stock,0)<v_qty then raise exception 'Insufficient stock for %',v_product.name;end if;
   v_line:=v_qty*coalesce(v_product.price,0);v_subtotal:=v_subtotal+v_line;
   insert into public.sajilohub_order_items(order_id,product_record_id,product_name,sku,quantity,unit_price,line_total) values(v_order,v_product.id,v_product.name,coalesce(v_product.sku,''),v_qty,v_product.price,v_line);
   update public.sajilohub_retail_products set stock=stock-v_qty,updated_at=now() where id=v_product.id and business_id=v_business;
  end loop;
  v_commission:=round(v_subtotal*v_percent/100,2);
  update public.sajilohub_orders set subtotal=v_subtotal,total=v_subtotal,commission_amount=v_commission,updated_at=now() where id=v_order;
  v_total:=v_total+v_subtotal;
  v_orders:=v_orders||jsonb_build_array(jsonb_build_object('business_id',v_business,'business_name',v_business_name,'order_id',v_order,'subtotal',v_subtotal,'commission_percent',v_percent,'commission_amount',v_commission));
 end loop;
 return jsonb_build_object('order_group_id',v_group,'invoice_number',v_invoice,'total',v_total,'business_orders',v_orders);
end;
$$;
grant execute on function public.create_multi_business_store_order(jsonb,text,text,text,text) to authenticated;
create or replace function public.customer_portal_my_deliveries_all()
returns setof jsonb language sql stable security definer set search_path=public as $$
 select jsonb_build_object('job_id',o.id,'invoice_number',o.order_number,'business_name',org.name,'status',case when o.status='on_the_way' then 'out_for_delivery' else o.status end,'created_at',o.created_at,'delivery_address',o.delivery_address,'delivery_person',coalesce(a.display_name,''),'otp_verified_at',o.delivered_at,'total_amount',o.total,'order_group_id',o.order_group_id)
 from public.sajilohub_orders o join public.sajilohub_organizations org on org.id=o.organization_id
 left join public.sajilohub_user_accounts a on a.user_id=o.assigned_delivery_user_id and a.organization_id=o.organization_id
 where o.customer_user_id=auth.uid() order by o.created_at desc;
$$;
grant execute on function public.customer_portal_my_deliveries_all() to authenticated;
