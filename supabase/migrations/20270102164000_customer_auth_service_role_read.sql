-- The customer-auth Edge Function uses the service role to resolve existing shared usernames.
-- Grant only the read permission it needs; customer data remains protected from anon clients by RLS.
grant select on table public.sajilohub_customer_profiles to service_role;
