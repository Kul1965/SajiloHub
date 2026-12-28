# SajiloHub — Database Design

**Document version:** 1.0  
**Status:** Proposed logical schema; not yet applied to a database.

## 1. Design principles

- PostgreSQL is the authoritative source for online data.
- All tenant-owned records must be scoped to an organization.
- Use UUID primary keys unless an external identifier is required.
- Store money as `numeric(18,2)` with an explicit currency code where multiple currencies may occur.
- Financial records are append-only after posting; use reversals/adjustments for corrections.
- Use idempotency keys for every retryable financial or sync operation.
- Apply RLS and least-privilege grants to every exposed table.
- Add indexes for tenant scope, foreign keys, status, and common lookup paths.
- Store timestamps in `timestamptz`; keep business timezone as organization configuration.

## 2. Identity and organization

### profiles
- `id uuid primary key references auth.users(id)`
- `display_name text`
- `phone text null`
- `created_at timestamptz`, `updated_at timestamptz`

### organizations
- `id uuid primary key`
- `name text not null`
- `slug text unique not null`
- `status text` (pending, active, suspended)
- `timezone text`
- `created_at timestamptz`, `updated_at timestamptz`

### organization_members
- `id uuid primary key`
- `organization_id uuid not null references organizations`
- `user_id uuid not null references profiles`
- `status text` (invited, active, suspended, revoked)
- `joined_at timestamptz null`
- Unique active membership rules must prevent unintended duplicate membership.

### platform_admins
- `user_id uuid primary key references profiles`
- `status text not null`
- `created_at timestamptz`
- Admin status must be managed only by trusted server-side administration, never client-editable metadata.

## 3. System catalog and dashboards

### system_catalog
- `id uuid primary key`
- `system_key text unique not null`
- `name text not null`
- `description text`
- `status text` (draft, available, retired)
- `current_version text`

### organization_systems
- `id uuid primary key`
- `organization_id uuid not null references organizations`
- `system_id uuid not null references system_catalog`
- `status text` (requested, approved, active, suspended)
- `enabled_at timestamptz null`
- Unique constraint on organization + system.

### system_features
- `id uuid primary key`
- `system_id uuid not null references system_catalog`
- `feature_key text not null`
- `enabled_by_default boolean not null default false`
- Unique system + feature key.

### system_dashboards
- `id uuid primary key`
- `system_id uuid not null references system_catalog`
- `dashboard_key text not null`
- `name text not null`
- `route text not null`
- `status text not null`
- Unique system + dashboard key.

### dashboard_widgets
- `id uuid primary key`
- `dashboard_id uuid not null references system_dashboards`
- `widget_key text not null`
- `configuration jsonb not null default '{}'`
- `display_order integer not null default 0`

## 4. Roles and permissions

### organization_roles
- `id uuid primary key`
- `organization_id uuid not null references organizations`
- `role_key text not null`
- `name text not null`
- Unique organization + role key.

### permissions
- `id uuid primary key`
- `permission_key text unique not null`
- `description text`

### role_permissions
- `role_id uuid not null references organization_roles`
- `permission_id uuid not null references permissions`
- Composite primary key (role_id, permission_id).

### member_roles
- `member_id uuid not null references organization_members`
- `role_id uuid not null references organization_roles`
- Composite primary key (member_id, role_id).

### member_permission_overrides
- `id uuid primary key`
- `member_id uuid not null references organization_members`
- `permission_id uuid not null references permissions`
- `effect text not null` (allow, deny)
- `reason text`
- `updated_by uuid references profiles`
- `updated_at timestamptz not null`
- Unique member + permission.

Permission evaluation must be deterministic: explicit deny overrides role grants; any exception must be documented and tested. Never trust client-submitted role or organization IDs without validating membership.

## 5. Devices and audit

### registered_devices
- `id uuid primary key`
- `organization_id uuid not null references organizations`
- `user_id uuid not null references profiles`
- `device_label text`
- `device_fingerprint_hash text not null`
- `status text not null` (active, revoked)
- `last_seen_at timestamptz`
- `created_at timestamptz not null`

Store only a suitable protected fingerprint/token representation; do not treat a browser fingerprint as strong identity proof.

### audit_logs
- `id uuid primary key`
- `organization_id uuid null references organizations`
- `actor_user_id uuid null references profiles`
- `action text not null`
- `target_type text`
- `target_id uuid null`
- `metadata jsonb not null default '{}'`
- `created_at timestamptz not null`

Audit logs should be append-only for application roles and should avoid secrets or unnecessary personal data.

## 6. Messenger

### conversations
- `id uuid primary key`
- `organization_id uuid not null references organizations`
- `conversation_type text not null`
- `created_by uuid references profiles`
- `created_at timestamptz not null`

### conversation_members
- `conversation_id uuid not null references conversations`
- `member_id uuid not null references organization_members`
- `joined_at timestamptz not null`
- `left_at timestamptz null`
- Composite primary key (conversation_id, member_id).

### messages
- `id uuid primary key`
- `organization_id uuid not null references organizations`
- `conversation_id uuid not null references conversations`
- `sender_member_id uuid not null references organization_members`
- `client_message_id uuid not null`
- `body text`
- `attachment_path text null`
- `created_at timestamptz not null`
- Unique sender/member + client_message_id for idempotent delivery.

### message_receipts
- `message_id uuid not null references messages`
- `member_id uuid not null references organization_members`
- `delivered_at timestamptz null`
- `read_at timestamptz null`
- Composite primary key (message_id, member_id).

## 7. Offline synchronization

### sync_receipts
- `id uuid primary key`
- `organization_id uuid not null references organizations`
- `actor_user_id uuid not null references profiles`
- `operation_id uuid not null`
- `operation_type text not null`
- `result text not null`
- `server_record_id uuid null`
- `processed_at timestamptz not null`
- Unique organization + operation_id.

### sync_conflicts
- `id uuid primary key`
- `organization_id uuid not null references organizations`
- `operation_id uuid not null`
- `record_type text not null`
- `record_id uuid not null`
- `conflict_payload jsonb not null`
- `status text not null` (open, resolved, dismissed)
- `resolution jsonb null`
- `created_at timestamptz not null`
- `resolved_at timestamptz null`

Client-side IndexedDB stores (not server tables):
- `cache_records`
- `outbox_operations`
- `sync_metadata`
- `local_conflicts`

## 8. Release management

### app_releases
- `id uuid primary key`
- `version text unique not null`
- `status text not null` (draft, testing, approved, pilot, rollout, paused, rolled_back)
- `release_notes text`
- `created_by uuid references profiles`
- `created_at timestamptz not null`

### release_tests
- `id uuid primary key`
- `release_id uuid not null references app_releases`
- `test_name text not null`
- `status text not null`
- `evidence jsonb`
- `tested_at timestamptz`

### release_approvals
- `id uuid primary key`
- `release_id uuid not null references app_releases`
- `approver_user_id uuid not null references profiles`
- `decision text not null` (approved, rejected)
- `notes text`
- `decided_at timestamptz not null`

### release_rollouts
- `id uuid primary key`
- `release_id uuid not null references app_releases`
- `organization_id uuid null references organizations`
- `rollout_stage text not null`
- `status text not null`
- `started_at timestamptz`
- `completed_at timestamptz`

## 9. Financial module requirements (module-specific schema to be designed before launch)

The core platform must not assume a single financial workflow. Each system module defines its own domain tables, but must follow:
- `numeric(18,2)` amounts and explicit currency.
- Stable idempotency key per submitted operation.
- Server-side validation and authorization.
- Append-only posted transactions, with reversal/adjustment records.
- Clear pending vs confirmed state for offline entries.
- No silent balance edits; balances should be reproducible from ledger entries.
- Audit trail for create, approve, post, reverse, and reconcile actions.

## 10. RLS and migration gate

Before any migration is applied:
1. Confirm the exact SajiloHub project reference and account.
2. Inspect existing schemas, tables, policies, functions, and migrations.
3. Review the migration SQL and rollback/recovery approach.
4. Enable RLS and create explicit SELECT/INSERT/UPDATE/DELETE policies as required.
5. Test cross-organization access denial with at least two test organizations.
6. Test role changes, revoked membership, and device revocation.
7. Test offline retry/idempotency and concurrent edits.
8. Only then apply to the intended project.

**This design is documentation only. No tables, policies, or migrations have been applied.**
