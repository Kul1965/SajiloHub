-- Re-publish the public customer directory RPC and refresh PostgREST's schema cache.
CREATE OR REPLACE FUNCTION public.customer_portal_business_directory()
RETURNS TABLE(business_name text, business_slug text, business_type text, store_enabled boolean)
LANGUAGE sql
STABLE
SECURITY DEFINER
SET search_path TO 'public'
AS $function$
  select b.name,b.slug,b.business_type,
         coalesce((bs.settings->'online_store'->>'enabled')::boolean,false)
  from public.businesses b
  left join public.business_settings bs on bs.business_id=b.id
  where b.status='active'
  order by b.name;
$function$;

GRANT EXECUTE ON FUNCTION public.customer_portal_business_directory() TO anon, authenticated;
NOTIFY pgrst, 'reload schema';
