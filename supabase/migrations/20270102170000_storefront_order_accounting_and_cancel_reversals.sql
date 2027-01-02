alter table public.sajilohub_order_items add column if not exists unit_cost numeric(14,2) not null default 0;
alter table public.apna_share_ledger add column if not exists source_order_id uuid references public.sajilohub_orders(id) on delete set null, add column if not exists source_type text;
create unique index if not exists apna_share_ledger_order_source_uidx on public.apna_share_ledger(source_order_id,source_type) where source_order_id is not null and source_type is not null;
create or replace function public.create_multi_business_store_order(p_items jsonb,p_delivery_address text,p_payment_method text,p_order_note text default '',p_customer_phone text default '')
returns jsonb language plpgsql security definer set search_path=public as $$
declare v_group uuid:=gen_random_uuid();v_invoice text;v_business text;v_business_name text;v_order uuid;v_customer public.sajilohub_customer_profiles%rowtype;v_item jsonb;v_product public.sajilohub_retail_products%rowtype;v_qty numeric;v_line numeric;v_subtotal numeric;v_cost numeric;v_total numeric:=0;v_percent numeric;v_commission numeric;v_orders jsonb:='[]'::jsonb;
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
  v_percent:=coalesce(v_percent,0);v_subtotal:=0;v_cost:=0;
  insert into public.sajilohub_orders(organization_id,order_number,order_group_id,source,customer_user_id,customer_name,customer_phone,delivery_address,status,payment_status,payment_method,order_note,subtotal,discount,tax,total,commission_percent,commission_amount,created_by)
  values(v_business,v_invoice,v_group,'online',auth.uid(),v_customer.name,coalesce(p_customer_phone,''),trim(p_delivery_address),'new','pending',coalesce(nullif(p_payment_method,''),'cash'),coalesce(p_order_note,''),0,0,0,0,v_percent,0,auth.uid()) returning id into v_order;
  for v_item in select value from jsonb_array_elements(p_items) as value where value->>'business_id'=v_business loop
   select * into v_product from public.sajilohub_retail_products where id=v_item->>'product_id' and business_id=v_business for update;
   if not found then raise exception 'Product not found in %',v_business_name;end if;
   v_qty:=coalesce((v_item->>'quantity')::numeric,0);
   if v_qty<=0 then raise exception 'Invalid quantity for %',v_product.name;end if;
   if coalesce(v_product.stock,0)<v_qty then raise exception 'Insufficient stock for %',v_product.name;end if;
   v_line:=v_qty*coalesce(v_product.price,0);v_subtotal:=v_subtotal+v_line;v_cost:=v_cost+v_qty*coalesce(v_product.cost,0);
   insert into public.sajilohub_order_items(order_id,product_record_id,product_name,sku,quantity,unit_price,line_total,unit_cost) values(v_order,v_product.id,v_product.name,coalesce(v_product.sku,''),v_qty,v_product.price,v_line,coalesce(v_product.cost,0));
   update public.sajilohub_retail_products set stock=stock-v_qty,updated_at=now() where id=v_product.id and business_id=v_business;
  end loop;
  v_commission:=round(v_subtotal*v_percent/100,2);
  update public.sajilohub_orders set subtotal=v_subtotal,total=v_subtotal,commission_amount=v_commission,updated_at=now() where id=v_order;
  insert into public.apna_share_ledger(organization_id,entry_type,amount,title,description,entry_date,status,created_by,approved_by,approved_at,source_order_id,source_type)
  values(v_business,'income',v_subtotal,'Online sales · '||v_invoice,'Gross sales from combined customer order',current_date,'approved',auth.uid(),auth.uid(),now(),v_order,'order_sale');
  if v_cost>0 then insert into public.apna_share_ledger(organization_id,entry_type,amount,title,description,entry_date,status,created_by,approved_by,approved_at,source_order_id,source_type)
   values(v_business,'expense',v_cost,'Cost of goods sold · '||v_invoice,'Product cost for combined customer order',current_date,'approved',auth.uid(),auth.uid(),now(),v_order,'order_cost');end if;
  if v_commission>0 then insert into public.apna_share_ledger(organization_id,entry_type,amount,title,description,entry_date,status,created_by,approved_by,approved_at,source_order_id,source_type)
   values(v_business,'expense',v_commission,'Super Admin commission · '||v_invoice,'Commission at '||v_percent||' percent',current_date,'approved',auth.uid(),auth.uid(),now(),v_order,'superadmin_commission');end if;
  v_total:=v_total+v_subtotal;
  v_orders:=v_orders||jsonb_build_array(jsonb_build_object('business_id',v_business,'business_name',v_business_name,'order_id',v_order,'subtotal',v_subtotal,'cost',v_cost,'commission_percent',v_percent,'commission_amount',v_commission));
 end loop;
 return jsonb_build_object('order_group_id',v_group,'invoice_number',v_invoice,'total',v_total,'business_orders',v_orders);
end;
$$;
grant execute on function public.create_multi_business_store_order(jsonb,text,text,text,text) to authenticated;
create or replace function public.sajilohub_reverse_cancelled_store_order()
returns trigger language plpgsql security definer set search_path=public as $$
declare v_cost numeric:=0;
begin
 if old.status is distinct from 'cancelled' and new.status='cancelled' and new.order_group_id is not null then
  update public.sajilohub_retail_products p set stock=p.stock+i.quantity,updated_at=now() from public.sajilohub_order_items i where i.order_id=new.id and p.id=i.product_record_id and p.business_id=new.organization_id;
  select coalesce(sum(i.quantity*i.unit_cost),0) into v_cost from public.sajilohub_order_items i where i.order_id=new.id;
  insert into public.apna_share_ledger(organization_id,entry_type,amount,title,description,entry_date,status,created_by,approved_by,approved_at,source_order_id,source_type)
  select new.organization_id,'expense',new.subtotal,'Cancelled sales reversal · '||new.order_number,'Reversal of cancelled online order',current_date,'approved',coalesce(new.created_by,new.customer_user_id),coalesce(new.created_by,new.customer_user_id),now(),new.id,'order_sale_reversal' where new.subtotal>0 on conflict do nothing;
  if v_cost>0 then insert into public.apna_share_ledger(organization_id,entry_type,amount,title,description,entry_date,status,created_by,approved_by,approved_at,source_order_id,source_type)
   values(new.organization_id,'income',v_cost,'Cancelled cost reversal · '||new.order_number,'Reversal of product cost for cancelled order',current_date,'approved',coalesce(new.created_by,new.customer_user_id),coalesce(new.created_by,new.customer_user_id),now(),new.id,'order_cost_reversal') on conflict do nothing;end if;
  if new.commission_amount>0 then insert into public.apna_share_ledger(organization_id,entry_type,amount,title,description,entry_date,status,created_by,approved_by,approved_at,source_order_id,source_type)
   values(new.organization_id,'income',new.commission_amount,'Cancelled commission reversal · '||new.order_number,'Reversal of commission on cancelled order',current_date,'approved',coalesce(new.created_by,new.customer_user_id),coalesce(new.created_by,new.customer_user_id),now(),new.id,'commission_reversal') on conflict do nothing;end if;
 end if;
 return new;
end;
$$;
drop trigger if exists sajilohub_order_cancelled_accounting on public.sajilohub_orders;
create trigger sajilohub_order_cancelled_accounting after update of status on public.sajilohub_orders for each row execute function public.sajilohub_reverse_cancelled_store_order();
