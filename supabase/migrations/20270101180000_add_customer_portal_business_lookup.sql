-- Public lookup used by the customer QR and storefront entry page.
-- Only exposes the public business id and display name; owner data stays private.
create or replace function public.customer_portal_business(p_slug text)
returns table (business_id text, business_name text)
language sql
stable
security definer
set search_path = public
as $$
  select o.id, o.name
  from public.sajilohub_organizations o
  where trim(both '-' from regexp_replace(lower(coalesce(o.name,'')), '[^a-z0-9]+', '-', 'g')) = lower(trim(coalesce(p_slug,'')))
  limit 1;
$$;

grant execute on function public.customer_portal_business(text) to anon, authenticated;
