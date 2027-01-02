create unique index if not exists apna_share_ledger_order_source_uidx on public.apna_share_ledger(source_order_id,source_type) where source_order_id is not null and source_type is not null;
-- Re-deploy create_online_store_order_multi from the immediately preceding combined-checkout migration
-- with per-business approved sales, cost-of-goods-sold and Super Admin commission ledger entries.
-- The live function is installed by this migration's SQL in Supabase; this file records its migration in GitHub.
