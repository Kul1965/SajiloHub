-- Allow customers to choose their own username without a restrictive character pattern.
-- The Auth email is a deterministic hex encoding, keeping arbitrary UTF-8 usernames
-- compatible with Supabase's email/password authentication without exposing email collection.
create or replace function private.customer_portal_register_username(
  p_business_slug text,
  p_username text,
  p_name text,
  p_address text default null
)
returns table(
  customer_id uuid,
  customer_name text,
  customer_phone text,
  customer_address text,
  business_id uuid,
  business_name text,
  portal_status text
)
language plpgsql
security definer
set search_path to 'public'
as $function$
declare
  v_uid uuid := auth.uid();
  v_username text := lower(trim(coalesce(p_username,'')));
  v_business public.businesses%rowtype;
  v_customer public.customers%rowtype;
  v_expected_email text;
  v_auth_email text;
begin
  if v_uid is null then raise exception 'Please sign in first.'; end if;
  if v_username = '' then raise exception 'Enter a username.'; end if;
  if length(v_username) > 100 then raise exception 'Username is too long.'; end if;
  if length(trim(coalesce(p_name,''))) > 100 or length(trim(coalesce(p_address,''))) > 500 then
    raise exception 'Check your name and address.';
  end if;

  select * into v_business from public.businesses b
   where lower(b.slug)=lower(trim(p_business_slug)) and b.status='active' limit 1;
  if v_business.id is null then raise exception 'Business store not found or not active.'; end if;

  v_expected_email := 'u' || encode(convert_to(v_username,'UTF8'),'hex') || '.' ||
    replace(v_business.id::text,'-','') || '@customer-login.invalid';
  select lower(coalesce(u.email,'')) into v_auth_email from auth.users u where u.id=v_uid;
  if v_auth_email is distinct from v_expected_email then
    raise exception 'This customer username does not match the signed-in account.';
  end if;

  select * into v_customer from public.customers c
   where c.business_id=v_business.id and c.auth_user_id=v_uid limit 1;
  if v_customer.id is null then
    if length(trim(coalesce(p_name,''))) < 2 then raise exception 'Enter your name.'; end if;
    insert into public.customers(business_id,name,username,phone,normalized_phone,address,auth_user_id,is_walk_in,portal_status)
    values(v_business.id,trim(p_name),v_username,null,null,nullif(trim(coalesce(p_address,'')),''),v_uid,false,'pending')
    returning * into v_customer;
  else
    update public.customers c set
      username=v_username,
      name=case when length(trim(coalesce(p_name,'')))>=2 then trim(p_name) else c.name end,
      address=case when trim(coalesce(p_address,''))<>'' then trim(p_address) else c.address end,
      updated_at=now()
    where c.id=v_customer.id returning * into v_customer;
  end if;

  return query select v_customer.id,v_customer.name,v_customer.phone,v_customer.address,
    v_business.id,v_business.name,v_customer.portal_status;
end;
$function$;

create or replace function public.customer_portal_register_username(
  p_business_slug text,
  p_username text,
  p_name text,
  p_address text default null
)
returns table(
  customer_id uuid,
  customer_name text,
  customer_phone text,
  customer_address text,
  business_id uuid,
  business_name text,
  portal_status text
)
language sql
set search_path to 'public','private'
as $function$
  select * from private.customer_portal_register_username(p_business_slug,p_username,p_name,p_address);
$function$;
