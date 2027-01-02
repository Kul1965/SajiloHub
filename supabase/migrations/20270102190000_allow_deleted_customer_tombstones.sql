-- Allow soft-delete tombstones so stale offline/local caches cannot resurrect deleted customers.
-- The application hides rows with source='deleted' and excludes them before customer upserts.
ALTER TABLE public.sajilohub_customers
  DROP CONSTRAINT IF EXISTS sajilohub_customers_source_check;

ALTER TABLE public.sajilohub_customers
  ADD CONSTRAINT sajilohub_customers_source_check
  CHECK (source = ANY (ARRAY['admin'::text, 'self'::text, 'deleted'::text]));
