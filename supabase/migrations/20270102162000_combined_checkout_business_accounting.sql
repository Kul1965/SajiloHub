create unique index if not exists apna_share_ledger_order_source_uidx on public.apna_share_ledger(source_order_id,source_type) where source_order_id is not null and source_type is not null;
create or replace function public.create_online_store_order_multi(p_items jsonb,p_delivery_address text,p_payment_method text,p_order_note text default '',p_customer_phone text default '')
returns jsonb language plpgsql security definer set search_path=public as $$
declare item jsonb; prod public.sajilohub_retail_products%rowtype; cust record; bid text; bname text; v_owner uuid; v_group uuid:=gen_random_uuid(); v_order uuid; v_inv text; v_qty numeric; v_line numeric; v_subtotal numeric; v_cost numeric; v_percent numeric; v_commission numeric; v_orders jsonb:='[]'::jsonb; v_total numeric:=0; v_count integer:=0;
begin
 if auth.uid() is null then raise exception 'Please sign in first'; end if;
 if length(trim(coalesce(p_delivery_address,'')))<5 then raise exception 'Enter delivery address'; end if;
 if jsonb_typeof(p_items)<>'array' or jsonb_array_length(p_items)=0 then raise exception 'Cart is empty'; end if;
 if p_payment_method not in ('cash','upi') then raise exception 'Invalid payment method'; end if;
 for item in select * from jsonb_array_elements(p_items) loop
  select * into prod from public.sajilohub_retail_products where id=item->>'product_id' for update;
  if not found then raise exception 'A product in your cart is no longer available'; end if;
  v_qty:=coalesce((item->>'quantity')::numeric,0); if v_qty<=0 or v_qty>99 then raise exception 'Invalid product quantity'; end if;
  if coalesce(prod.stock,0)<v_qty then raise exception 'Insufficient stock for %',prod.name; end if;
 end loop;
 for bid in select distinct p.business_id from public.sajilohub_retail_products p join (select value->>'product_id' as product_id from jsonb_array_elements(p_items)) x on x.product_id=p.id order by p.business_id loop
  select name,owner_id into bname,v_owner from public.sajilohub_organizations where id=bid;
  if bname is null then raise exception 'Business not found'; end if;
  perform public.customer_portal_ensure_business_profile(trim(both '-' from regexp_replace(lower(bname),'[^a-z0-9]+','-','g')));
  select p.name,p.address,coalesce(c.phone,p_customer_phone) as phone into cust from public.sajilohub_customer_profiles p left join public.sajilohub_customers c on c.business_id=p.business_id and c.user_id=p.user_id where p.user_id=auth.uid() and p.business_id=bid;
  if not found then raise exception 'Customer profile could not be linked to %',bname; end if;
  v_subtotal:=0;
  for item in select * from jsonb_array_elements(p_items) loop
   select * into prod from public.sajilohub_retail_products where id=item->>'product_id' and business_id=bid for update; if not found then continue; end if;
   v_qty:=(item->>'quantity')::numeric;v_line:=v_qty*coalesce(prod.price,0);v_subtotal:=v_subtotal+v_line;
  end loop;
  select coalesce(commission_percent,0) into v_percent from public.sajilohub_business_commission_settings where organization_id=bid;v_percent:=coalesce(v_percent,0);
  if v_percent<0 or v_percent>100 then raise exception 'Invalid commission setting for %',bname; end if;
  v_commission:=round(v_subtotal*v_percent/100,2);v_inv:='WEB-'||to_char(now(),'YYMMDD')||'-'||upper(substr(replace(v_group::text,'-',''),1,8));
  insert into public.sajilohub_orders(organization_id,order_number,source,customer_user_id,customer_name,customer_phone,delivery_address,status,payment_status,subtotal,discount,tax,total,created_by,order_group_id,payment_method,order_note,commission_percent,commission_amount)
  values(bid,v_inv,'online',auth.uid(),cust.name,coalesce(nullif(p_customer_phone,''),cust.phone,''),trim(p_delivery_address),'new','pending',v_subtotal,0,0,v_subtotal,auth.uid(),v_group,p_payment_method,coalesce(p_order_note,''),v_percent,v_commission) returning id into v_order;
  v_cost:=0;
  for item in select * from jsonb_array_elements(p_items) loop
   select * into prod from public.sajilohub_retail_products where id=item->>'product_id' and business_id=bid for update; if not found then continue; end if;
   v_qty:=(item->>'quantity')::numeric;v_line:=v_qty*coalesce(prod.price,0);v_cost:=v_cost+v_qty*coalesce(prod.cost,0);
   insert into public.sajilohub_order_items(order_id,product_record_id,product_name,sku,quantity,unit_price,line_total,unit_cost) values(v_order,prod.id,prod.name,coalesce(prod.sku,''),v_qty,prod.price,v_line,coalesce(prod.cost,0));
   update public.sajilohub_retail_products set stock=stock-v_qty,updated_at=now() where id=prod.id;
  end loop;
  if v_subtotal>0 then insert into public.apna_share_ledger(organization_id,entry_type,amount,title,description,entry_date,status,created_by,approved_by,approved_at,source_order_id,source_type) values(bid,'income',v_subtotal,'Online sales · '||v_inv,'Combined customer checkout · '||bname,current_date,'approved',auth.uid(),v_owner,now(),v_order,'order_sale') on conflict do nothing; end if;
  if v_cost>0 then insert into public.apna_share_ledger(organization_id,entry_type,amount,title,description,entry_date,status,created_by,approved_by,approved_at,source_order_id,source_type) values(bid,'expense',v_cost,'Online product cost · '||v_inv,'Cost of goods sold · '||bname,current_date,'approved',auth.uid(),v_owner,now(),v_order,'order_cost') on conflict do nothing; end if;
  if v_commission>0 then insert into public.apna_share_ledger(organization_id,entry_type,amount,title,description,entry_date,status,created_by,approved_by,approved_at,source_order_id,source_type) values(bid,'expense',v_commission,'Super Admin commission · '||v_inv,'Commission at '||v_percent||'% · '||bname,current_date,'approved',auth.uid(),v_owner,now(),v_order,'order_commission') on conflict do nothing; end if;
  v_total:=v_total+v_subtotal;v_count:=v_count+1;v_orders:=v_orders||jsonb_build_array(jsonb_build_object('business_id',bid,'business_name',bname,'order_id',v_order,'invoice_number',v_inv,'subtotal',v_subtotal,'commission_percent',v_percent,'commission_amount',v_commission));
 end loop;
 return jsonb_build_object('ok',true,'order_group_id',v_group,'invoice_number',v_inv,'total',v_total,'business_count',v_count,'orders',v_orders);
end; $$;
grant execute on function public.create_online_store_order_multi(jsonb,text,text,text,text) to authenticated;