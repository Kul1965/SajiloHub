-- Product descriptions and public aggregate ratings for the online storefront.
alter table public.sajilohub_retail_products
  add column if not exists description text not null default '';

create or replace function public.get_storefront_catalog(p_slug text)
returns jsonb
language sql
stable
security definer
set search_path=public
as $$
  select jsonb_build_object(
    'products',coalesce(jsonb_agg(jsonb_build_object(
      'id',p.id,
      'name',p.name,
      'category',p.category,
      'description',coalesce(p.description,''),
      'selling_price',p.price,
      'available_stock',p.stock,
      'image_path',case when p.image_data like 'http%' then p.image_data else null end,
      'review_count',coalesce(rv.review_count,0),
      'average_rating',coalesce(rv.average_rating,0)
    ) order by p.name),'[]'::jsonb),
    'categories','[]'::jsonb
  )
  from public.sajilohub_retail_products p
  join public.sajilohub_organizations o on o.id=p.business_id
  left join lateral (
    select count(*)::integer as review_count,round(avg(r.rating)::numeric,1) as average_rating
    from public.storefront_reviews r
    where r.business_id=p.business_id
  ) rv on true
  where trim(both '-' from regexp_replace(lower(coalesce(o.name,'')), '[^a-z0-9]+', '-', 'g'))=lower(trim(coalesce(p_slug,'')))
    and coalesce(p.stock,0)>0;
$$;
grant execute on function public.get_storefront_catalog(text) to anon,authenticated;
