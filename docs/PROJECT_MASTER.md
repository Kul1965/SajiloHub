# SajiloHub — Project Master Plan

**Document version:** 1.1  
**Status:** Architecture baseline plus initial front-end shell; backend implementation has not started.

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
Supabase is the intended backend. The target project is the owner's SajiloHub project, reference `jmxmtavjfyfgkktpqcuq`, in `ap-south-1`. The project must be positively identified through the connector before any database operation. PostgreSQL stores authoritative data; Supabase Auth handles identity; Storage is for files; Realtime is used only where needed; Edge Functions handle trusted server-side operations.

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
    CHAT_HANDOFF.md
    SECURITY_RULES.md
    VERSION_POLICY.md
  tests/
```

## 11. Delivery sequence

1. Confirm target Supabase project access and inspect its existing schema.
2. Complete the front-end shell and navigation.
3. Establish environment configuration and safe deployment pipeline.
4. Implement organization registry and tenant isolation.
5. Implement system catalog and provisioning.
6. Implement dashboards and permission engine.
7. Implement authentication and device policy.
8. Implement offline storage, outbox, idempotent sync, and conflict resolution.
9. Implement Messenger with tenant-scoped access.
10. Add backup/recovery operations.
11. Add release approval, pilot, staged rollout, and rollback controls.
12. Run security, multi-tenant isolation, offline, sync, and regression tests before production rollout.

## 12. Current implementation status (2026-12-28)

### GitHub
- Repository: `Kul1965/SajiloHub`
- Default branch: `main`
- `docs/PROJECT_MASTER.md` and `docs/DATABASE_DESIGN.md` exist as design documents.
- `index.html` is no longer empty. It contains a responsive initial application shell and working client-side navigation for Overview, Organizations, Systems, Dashboards and Settings.
- Latest front-end commit: `12f39da1e5d771e39f802f50348c69735ee1d673`.
- The navigation pages are placeholders, not connected features. No login, real organization records, system catalog, dashboard data, or permission engine is implemented.
- GitHub Pages/deployment status has not yet been verified.

### Supabase
- Target project reference supplied by the owner: `jmxmtavjfyfgkktpqcuq`; project name SajiloHub, organization shown as `acharya65`, region `ap-south-1`.
- The owner has authorized ChatGPT in the Supabase UI and sees “Supabase is connected”. The authorization screen showed organization `acharya65`, one project, and READ AND WRITE scopes.
- However, the Supabase connector runtime still exposes only two older linked accounts and lists four unrelated projects; it does not expose `jmxmtavjfyfgkktpqcuq`.
- Connector-visible unrelated projects must never be used as substitutes. Do not modify `demo2-workspace`, `FOOD_CART_DB`, `All-in-One-app`, or `BP-Marketplace-India`.
- No Supabase SQL, tables, policies, migrations, functions, or data have been changed.
- Next backend action: resolve connector account refresh/link issue; once the exact project is visible, use read-only inspection first (project metadata, schemas, tables, policies, functions, migrations) before proposing any migration.

## 13. Working rules for every future chat

1. Continue only the SajiloHub repository `Kul1965/SajiloHub`, branch `main`, unless the owner explicitly requests otherwise.
2. Do not touch Food Cart, Billing-2POS, Billing-3POS, All-in-One-app, BP-Marketplace, or any other old project.
3. Do not guess at code changes. Inspect the current file and actual issue first.
4. Do not claim a feature is complete until it is implemented and checked.
5. Keep existing working features. Prefer small, reversible changes and test after each change.
6. Do not ask the owner to write code manually; handle code, commits and checks directly where tools permit.
7. Never ask for passwords, OTPs, anon/service keys, or secrets in chat. Never put a service-role key in front-end code.
8. Never run database writes until the exact SajiloHub project reference is confirmed in the connector and the migration is reviewed.
9. Keep user instructions simple, step-by-step, in conversational Nepali/Hinglish.
10. When uncertain, ask one short clarification rather than making assumptions.

**Truthful status:** SajiloHub has an initial navigable front-end shell and architecture documents. It is not yet a functioning multi-tenant application, and its Supabase database has not been connected or modified.


## 14. Dashboard architecture decision (approved 2026-12-28)

**Decision:** Use shared dashboard templates plus system-specific custom dashboards. The rule is part of the product architecture and applies to future systems.

### 14.1 Shared dashboards
Maintain reusable dashboard templates for common roles and workflows (for example, Owner/Admin, Manager, Staff, Customer/Member, and Reports). A system may enable only the shared templates that make sense for that system. Shared templates provide a consistent navigation and interaction foundation; they do not imply identical data or permissions across systems.

### 14.2 System-specific custom dashboards
Each system may have additional dashboards designed for its own operational roles and workflows (for example, Cashier/Kitchen/Waiter in Restaurant, or Collection Staff/Member in Kistha). These dashboards belong to their system and must not leak data or capabilities across systems or organizations.

### 14.3 Creation and assignment authority
- **Only Platform Admin may create, define, publish, or add a new dashboard to the platform/dashboard catalog.**
- Platform Admin controls dashboard templates, system-specific dashboard definitions, availability, lifecycle and release.
- Organization Owner may select/activate dashboards already made available to that organization and assign eligible staff to them.
- Organization Owner may configure member access and permissions within the organization's allowed scope, but may not create a new dashboard or alter the platform-wide dashboard definition.
- A dashboard may be unavailable to an organization until Platform Admin publishes or enables it for that organization/system.

### 14.4 Authorization and isolation
- Dashboard visibility is not authorization. Every action and data query must be independently authorized by server-enforced permissions.
- A user may be assigned multiple dashboards where permitted; each dashboard exposes only the actions and records allowed by that user's effective permissions.
- Enforce organization scope on every tenant-owned record and operation. A dashboard in one organization must never expose another organization's data.
- Keep system boundaries explicit; shared UI components must not grant cross-system access.
- Record sensitive dashboard/catalog changes and permission changes in the audit trail.

### 14.5 Safe lifecycle and compatibility
Dashboard additions, updates, deactivation and version changes must follow the approved release process: Platform Admin testing and approval, pilot, staged rollout and recovery/rollback safeguards. Deactivating a dashboard must not silently delete its underlying business records, history or audit trail. Existing organizations and workflows must remain compatible unless a reviewed migration and explicit rollout plan says otherwise.

### 14.6 Implementation implications
The dashboard model must distinguish shared templates from system-specific definitions and link published dashboards to systems, organization availability, member assignments and permission policies. The implementation must enforce Platform Admin-only dashboard creation on the trusted server/backend; hiding the create control in the UI is insufficient. Organization Owner operations are limited to selecting available dashboards and assigning/configuring access within their organization.
