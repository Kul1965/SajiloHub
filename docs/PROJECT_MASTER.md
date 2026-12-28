# SajiloHub — Project Master Plan

**Document version:** 1.0  
**Status:** Architecture baseline; implementation not yet deployed.

## 1. Product direction

SajiloHub is a cloud-connected, offline-capable, multi-organization platform.

**Hierarchy:** One App → Multiple Organizations → Multiple Systems → Multiple Dashboards.

- One organization may use several systems.
- Each system may expose multiple dashboards.
- Organization data must remain isolated from every other organization.
- Platform Admin controls which systems are available and their release lifecycle.
- Organization Owner/Manager manages members and assigns permissions.
- The exact system-request/approval workflow is a product decision still to be finalized.

## 2. Core capabilities

1. Organization registration and onboarding.
2. System catalog and organization system provisioning.
3. Multiple dashboards per system.
4. Roles, permissions, and per-member permission overrides.
5. QR + PIN sign-in; password + OTP recovery/step-up verification.
6. Shared Messenger service with organization-scoped conversations.
7. Offline data access and durable operation queue.
8. Device/session limits configurable by organization Owner/Manager.
9. Platform Admin-configured backup schedule and restore checks.
10. Tested, approved, staged software releases with rollback/recovery plan.

## 3. Proposed architecture

### Client
Responsive web application/PWA with an application shell, organization selector, system selector, dashboard router, and accessible mobile-first UI.

### Core services
- Authentication and session management
- Organization registry and membership
- System catalog and entitlements
- Authorization/permission engine
- Device and session policy
- Audit logging
- Release management

### System modules
Systems are independently versioned modules. Initial examples may include Kistha, Billing, and Inventory; these are examples, not a commitment to enable them all at launch.

### Backend
Supabase is the intended backend, subject to confirming access to the exact SajiloHub project. PostgreSQL stores authoritative data; Supabase Auth handles identity; Storage is for files; Realtime is used only where needed; Edge Functions handle trusted server-side operations.

## 4. Tenant isolation and security

- Every tenant-owned record must carry an organization scope, directly or through a securely enforced parent relation.
- Enable and test Row Level Security (RLS) on every exposed tenant table.
- Authorization must be enforced server-side; hiding UI controls is not security.
- Never put a service-role/secret key in browser code.
- Do not use user-editable profile metadata as the source of authorization.
- Use explicit grants and policies; authenticated status alone is not sufficient.
- Platform Admin access must be limited, justified, and audited.
- Messenger private conversations must not be routinely readable by Platform Admin. Exceptional access, if ever supported, must be narrow, reasoned, time-limited, and audited.

## 5. Offline-first behaviour

The application is online-capable but must continue selected workflows offline.

Local browser storage (IndexedDB) holds only the required cache and durable pending operations:
- Cached dashboard data
- Member and permitted profile edits
- Draft installment/payment/billing operations
- Pending Messenger messages
- Sync metadata and conflict records

Sync states: **Pending → Syncing → Synced**, with **Conflict** when reconciliation is needed.

Rules:
- Each financial operation receives a stable unique idempotency/transaction ID before retry.
- Server validates all financial writes; never trust client totals or balances.
- Pending offline financial entries are visibly marked pending and are not represented as server-confirmed payments until accepted.
- Duplicate retries must not create duplicate transactions.
- Preserve an audit trail; correct posted financial entries with reversal/adjustment records rather than silently overwriting history.
- Concurrent edits must be detected and resolved explicitly; do not silently discard either side.
- Clear user-facing status and retry feedback are required.

## 6. Authentication and devices

- Support QR + PIN and password-based sign-in.
- OTP may be used for recovery or additional verification.
- Do not make an inaccessible in-app Messenger the only OTP recovery channel for a logged-out user. Provide a verified external channel or trusted-device recovery path.
- Enforce configurable device/session limits, with secure revocation and clear user messaging.

## 7. Messenger

One shared messaging engine serves all organizations. Conversation membership and message access are organization-scoped. Validate sender membership and recipient access on every operation. Offline messages enter the durable outbox and are delivered idempotently after reconnection.

## 8. Releases and compatibility

The selected release policy is **Platform Admin testing and approval before rollout**:
1. Build and automated checks.
2. Platform Admin test environment validation.
3. Explicit approval.
4. Small pilot rollout.
5. Monitor errors and data integrity.
6. Staged rollout to all organizations.
7. Rollback or forward-fix plan, with database migration compatibility.

Use backward-compatible migrations where possible (expand → migrate → contract). Never remove or reinterpret existing customer data during an application update without a reviewed migration and recovery plan.

## 9. Backups and recovery

Platform Admin configures backup schedule. Define retention, encryption, access control, and recovery objectives. Verify backups through periodic restore tests; a successful backup job alone is not proof of recoverability.

## 10. Suggested repository structure

```
SajiloHub/
  index.html
  app/
    core/
    auth/
    organizations/
    systems/
    dashboards/
    permissions/
    messenger/
    offline-sync/
    release-manager/
  modules/
    kistha/
    billing/
    inventory/
  supabase/
    migrations/
    functions/
    tests/
  docs/
    PROJECT_MASTER.md
    DATABASE_DESIGN.md
    SECURITY_RULES.md
    VERSION_POLICY.md
  tests/
```

## 11. Delivery sequence

1. Confirm target Supabase project access and inspect its existing schema.
2. Establish app shell, environment configuration, and safe deployment pipeline.
3. Implement organization registry and tenant isolation.
4. Implement system catalog and provisioning.
5. Implement dashboards and permission engine.
6. Implement authentication and device policy.
7. Implement offline storage, outbox, idempotent sync, and conflict resolution.
8. Implement Messenger with tenant-scoped access.
9. Add backup/recovery operations.
10. Add release approval, pilot, staged rollout, and rollback controls.
11. Run security, multi-tenant isolation, offline, sync, and regression tests before production rollout.

## 12. Current implementation status

- GitHub repository access: available for `Kul1965/SajiloHub`.
- Repository baseline inspected: default branch `main`; `index.html` is currently empty.
- Supabase project access: the intended project reference supplied by the owner is `jmxmtavjfyfgkktpqcuq`, but it is not yet visible in the connected Supabase accounts. No database changes have been made.
- No application code or database schema is claimed as implemented by this document.
