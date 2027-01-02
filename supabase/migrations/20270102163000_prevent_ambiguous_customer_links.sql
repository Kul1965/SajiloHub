create or replace function public.customer_portal_ensure_business_profile(p_business_slug text)
returns jsonb language plpgsql security definer set search_path=public as $$
declare bid text; base_username text; base_name text; base_address text; base_phone text; base_photo text; customer_id text; phone_digits text; matches integer:=0;
begin
 if auth.uid() is null then raise exception 'Please sign in first'; end if;
 select o.id into bid from public.sajilohub_organizations o where trim(both '-' from regexp_replace(lower(coalesce(o.name,'')),'[^a-z0-9]+','-','g'))=lower(trim(coalesce(p_business_slug,''))) limit 1;
 if bid is null then raise exception 'Shop not found'; end if;
 if exists(select 1 from public.sajilohub_customer_profiles p where p.user_id=auth.uid() and p.business_id=bid) then return jsonb_build_object('ok',true,'already_linked',true); end if;
 select p.username,p.name,p.address,coalesce(c.phone,''),c.photo_data into base_username,base_name,base_address,base_phone,base_photo from public.sajilohub_customer_profiles p left join public.sajilohub_customers c on c.business_id=p.business_id and c.user_id=p.user_id where p.user_id=auth.uid() order by p.updated_at desc limit 1;
 if base_username is null then raise exception 'Customer profile not found. Register once using your original shop account.'; end if;
 if exists(select 1 from public.sajilohub_customer_profiles p where p.business_id=bid and p.username=base_username and p.user_id<>auth.uid()) then raise exception 'This username is already used in this shop. Please contact the shop admin to link your profile.'; end if;
 phone_digits:=regexp_replace(coalesce(base_phone,''),'[^0-9]','','g');
 if phone_digits<>'' then select count(*) into matches from public.sajilohub_customers c where c.business_id=bid and c.user_id is null and regexp_replace(coalesce(c.phone,''),'[^0-9]','','g')=phone_digits; end if;
 if matches>1 then raise exception 'Multiple existing customer records have this phone number in %; ask the shop admin to merge them before linking.',p_business_slug; end if;
 if matches=1 then
  select c.id into customer_id from public.sajilohub_customers c where c.business_id=bid and c.user_id is null and regexp_replace(coalesce(c.phone,''),'[^0-9]','','g')=phone_digits order by c.created_at limit 1;
  update public.sajilohub_customers set user_id=auth.uid(),name=coalesce(nullif(name,''),base_name),address=coalesce(nullif(address,''),base_address),photo_data=coalesce(photo_data,base_photo),source='admin',updated_at=now() where business_id=bid and id=customer_id;
 else
  customer_id:='cu-'||replace(auth.uid()::text,'-','');
  insert into public.sajilohub_customers(id,business_id,user_id,name,phone,address,photo_data,source) values(customer_id,bid,auth.uid(),base_name,coalesce(base_phone,''),coalesce(base_address,''),base_photo,'self') on conflict(business_id,id) do update set user_id=excluded.user_id,updated_at=now();
 end if;
 insert into public.sajilohub_customer_profiles(user_id,business_id,username,name,address) values(auth.uid(),bid,base_username,base_name,coalesce(base_address,'')) on conflict(user_id,business_id) do update set username=excluded.username,name=excluded.name,address=excluded.address,updated_at=now();
 return jsonb_build_object('ok',true,'customer_id',customer_id,'business_id',bid);
end; $$;
grant execute on function public.customer_portal_ensure_business_profile(text) to authenticated;