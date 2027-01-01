-- Allow signed-in SajiloHub owners to use the retail product table.
-- Row-level security remains enforced by retail_products_owner_all.
grant select, insert, update, delete on table public.sajilohub_retail_products to authenticated;
