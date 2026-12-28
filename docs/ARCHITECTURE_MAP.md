# SajiloHub — Complete Architecture Map

**Version:** 1.0  
**Date:** 2026-12-28  
**Status:** Architecture baseline for owner review; no production database migration is included in this document.

## 1. Product hierarchy

```text
SajiloHub App
└── Platform Administration
    ├── Organization Registry
    ├── System Catalog and Entitlements
    ├── Shared Dashboard Templates
    ├── System-specific Dashboard Catalog
    ├── Release Approval and Staged Rollout
    └── Audit, Backup and Platform Operations

└── Organization (tenant boundary)
    ├── Organization Members, Roles and Permissions
    ├── Businesses (one or many)
    │   ├── Business A
    │   │   ├── Branch 1
    │   │   └── Branch 2
    │   └── Business B
    │       ├── Branch 1
    │       └── Branch 2
    ├── Enabled Systems (one or many)
    │   ├── System 1
    │   │   ├── Shared Dashboard Template(s)
    │   │   └── System-specific Dashboard(s)
    │   └── System 2
    │       ├── Shared Dashboard Template(s)
    │       └── System-specific Dashboard(s)
    └── Shared Organization Services
        ├── Messenger
        ├── Device and Session Management
        ├── Audit Trail
        └── Offline Sync
```

**Core rule:** One App → Multiple Organizations → Multiple Systems → Multiple Dashboards.  
**Business structure inside each organization:** One Organization → Multiple Businesses → Multiple Branches.

An organization may start with one business and one branch, then add more businesses and branches without creating another organization or losing existing records.

## 2. Ownership and scope

- **Organization** is the tenant/security boundary. Its records must never be visible to another organization.
- **Business** is an operational/legal business unit owned by one organization.
- **Branch** belongs to exactly one business and represents a physical or operational location.
- **System entitlement** is granted to an organization by the platform. A system can then be configured to operate across the organization's eligible businesses and branches.
- **Business/branch context** is selected in the app so POS, inventory, staff, reports and other modules operate on the correct scope.
- A user may have organization-wide, selected-business, or selected-branch access, but only within their active organization membership and assigned permissions.
- Shared platform services (such as Messenger) remain tenant-scoped and validate membership for every operation.

## 3. Dashboard architecture — approved decision

Use **shared dashboard templates plus system-specific custom dashboards**.

- Shared templates cover common roles/workflows such as Owner/Admin, Manager, Staff, Customer/Member and Reports.
- System-specific dashboards support workflows such as Cashier/Kitchen/Waiter or Collection Staff/Member.
- **Only Platform Admin may create, define, publish or add dashboards to the platform catalog.**
- Organization Owner can activate dashboards already published for the organization's enabled systems and assign eligible staff within the owner's permitted scope.
- Dashboard visibility never grants data access. Every action and query must pass server-side authorization.
- Dashboard assignments may be scoped to organization, business or branch, with explicit scope validation.

## 4. Main application layers

### A. Responsive client / PWA
- Application shell and navigation
- Organization, business and branch context selector
- System catalog launcher
- Dashboard router
- Shared UI components and system-specific module interfaces
- IndexedDB cache and durable offline outbox
- Clear online/offline and pending/synced/conflict indicators

### B. Core platform services
- Authentication and secure session lifecycle
- Organization registry and memberships
- Business and branch registry
- System catalog, entitlements and provisioning
- Role/permission evaluation
- Dashboard catalog and assignments
- Device/session policy
- Audit logging
- Messenger
- Offline synchronization and conflict resolution
- Release approval and rollout controls

### C. System modules
Each system is independently versioned and must declare its data scope, permissions, dashboards, migrations and compatibility requirements. Initial examples may include Kistha, Billing/POS and Inventory; these are examples, not a promise that every module is included in the first release.

### D. Supabase backend
- PostgreSQL: authoritative application data
- Supabase Auth: user identity and authentication
- Row Level Security: tenant and scope isolation
- Storage: private files with scoped access
- Realtime: only for workflows that need live updates
- Edge Functions: trusted server-side operations and privileged workflows

Never place service-role keys or other server secrets in browser code.

## 5. Data model — logical entities

### Platform
- platform_admins
- system_catalog
- system_versions
- shared_dashboard_templates
- system_dashboard_definitions
- app_releases
- release_tests
- release_approvals
- release_rollouts

### Tenant and operations
- organizations
- organization_members
- businesses
- branches
- organization_systems
- business_system_settings (only where a system needs business-level configuration)
- branch_system_settings (only where a system needs branch-level configuration)

### Authorization
- permissions
- organization_roles
- role_permissions
- member_roles
- member_permission_overrides
- dashboard_assignments
- member_scope_grants

### Shared services
- registered_devices
- audit_logs
- conversations
- conversation_members
- messages
- message_receipts
- sync_receipts
- sync_conflicts

### System-owned domain data
Each module owns its own tables. Every business/branch-scoped record must reference its owning organization and the relevant business/branch scope, with database constraints and RLS ensuring that the references all belong to the same organization.

## 6. Authorization model

Authorization is evaluated on the server from:
1. Authenticated user identity.
2. Active organization membership.
3. Active role grants.
4. Explicit member permission overrides (explicit deny wins by default).
5. Business/branch scope grants.
6. System entitlement and system-specific permission.
7. Resource ownership and organization consistency.

Do not trust organization, business, branch, role or permission IDs supplied by the browser without validating the complete relationship. Platform Admin-only operations must be enforced in trusted backend code, not only by hiding UI controls.

## 7. Offline and financial integrity

- Cache only the minimum permitted data in IndexedDB.
- Queue durable operations with a stable unique operation/idempotency ID.
- Use Pending → Syncing → Synced, or Conflict when reconciliation is required.
- Server validates all financial writes and recalculates authoritative totals/balances.
- An offline payment remains pending until the server accepts it.
- Duplicate retries must not create duplicate records.
- Posted financial records are append-only; use reversal/adjustment entries rather than silently overwriting history.
- Conflicting edits must be surfaced for explicit resolution.

## 8. Safe release lifecycle

1. Developer builds the release and automated checks run.
2. Platform Admin tests the release in a controlled environment.
3. Platform Admin explicitly approves or rejects it.
4. Approved release goes to a limited pilot.
5. Monitor errors, performance and data integrity.
6. Roll out in stages to organizations.
7. Pause, roll back application routing, or issue a forward-fix if required.
8. Use backward-compatible database migrations (expand → migrate → contract); never remove existing customer data as part of a routine release.

## 9. Development sequence

1. Confirm and inspect the exact SajiloHub Supabase project, read-only.
2. Complete and approve logical architecture and schema.
3. Build the client shell and safe module boundaries.
4. Implement tenant, business and branch foundations with RLS tests.
5. Implement authentication, memberships and scoped permissions.
6. Implement system catalog, entitlements and provisioning.
7. Implement shared and system-specific dashboards.
8. Implement IndexedDB, durable outbox and idempotent sync.
9. Implement Messenger, device/session controls and audit.
10. Implement system modules incrementally.
11. Implement backups, restore verification and release management.
12. Run mobile, tablet, desktop, security, tenant-isolation, offline and regression tests.

## 10. Non-negotiable safeguards

- Work only in `Kul1965/SajiloHub` unless the owner explicitly changes scope.
- Do not touch other repositories or Supabase projects.
- Inspect current code and database before changing them.
- Do not delete or break existing features without explicit owner approval.
- No production database write until the exact project is visible and existing schema has been inspected.
- No completion claim without evidence from tests.
- Update project documentation and handoff after meaningful changes.
