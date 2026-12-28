# SajiloHub — New Chat Handoff

**Purpose:** Paste this document or its link into a new ChatGPT chat to continue the same project without losing decisions or repeating setup.

## Project identity
- Project: SajiloHub
- GitHub: https://github.com/Kul1965/SajiloHub
- Repository: `Kul1965/SajiloHub`
- Branch: `main`
- Supabase project expected by owner: `jmxmtavjfyfgkktpqcuq`
- Supabase organization shown by owner: `acharya65`
- Region: `ap-south-1`

## Product architecture — do not change
**One App → Multiple Organizations → Multiple Systems → Multiple Dashboards.**

Each organization has isolated data. An organization can use multiple systems; each system can have multiple dashboards. Platform Admin controls system availability and release approvals. Organization Owner/Manager manages members and individual permissions.

Required capabilities:
- Organization registration and onboarding.
- System catalog and organization-specific system activation.
- Multiple dashboards per system.
- Roles and custom per-member permissions.
- QR + PIN login; password and OTP for recovery/step-up verification.
- Shared Messenger engine with strict organization isolation.
- Offline-first PWA with IndexedDB cache, durable outbox, sync and conflict handling.
- Financial operations use stable idempotency IDs; pending offline payments are not treated as confirmed until server validation.
- Configurable device/session limits.
- Admin-controlled backup schedule and tested restore.
- Release testing, explicit approval, pilot/staged rollout and rollback/recovery.
- Append-only posted financial records with reversal/adjustment instead of silent overwrite.

## Work already committed to GitHub
1. `docs/PROJECT_MASTER.md` — architecture, security, offline-first and release plan.
2. `docs/DATABASE_DESIGN.md` — proposed logical database design only; not applied.
3. `index.html` — responsive starter shell with client-side navigation:
   - Overview
   - Organizations
   - Systems
   - Dashboards
   - Settings

Latest front-end commit: `12f39da1e5d771e39f802f50348c69735ee1d673`.

Latest master-plan update commit: `610858e65e833323d84ac68146a8a79ea7ca85ed`.

Important: The navigation is working as a static front-end shell. The pages are placeholders. Login, real organization records, backend integration, database tables, permissions and live dashboards are NOT implemented. GitHub Pages deployment has not yet been verified.

## Supabase connection blocker — read carefully
The owner completed Supabase authorization in the UI. Their screenshot showed:
- Organization: `acharya65`
- Project count: 1
- Authorized app: ChatGPT
- Scope: Organization
- OAuth permission screen included READ AND WRITE.

The owner also sees “Supabase is connected” in ChatGPT.

But the Supabase connector tools still expose only these older linked accounts:
- Primary: `link_6b13afdb6690819199bcd2c16ef014d0`
- All-in-One-app: `link_6b1faa23329881918f95ffee0c72f180`

Those links list only four unrelated projects:
- `demo2-workspace` — `ndkroajgxvbvnmhldbuz`
- `FOOD_CART_DB` — `kbxpgdpqinwrkjhfafys`
- `All-in-One-app` — `afqobtagblejkefbywea`
- `BP-Marketplace-India` — `tnutibwpozkhsbogqtlo`

Target `jmxmtavjfyfgkktpqcuq` is not visible to the connector. Previous attempts to access it using either old link returned permission errors.

**Never use or modify the four unrelated projects as a substitute.** Do not ask the owner to repeat OAuth/Authorize steps again unless new evidence makes that necessary. Do not ask for OTP, password, anon key, service-role key or any secret.

Next backend step:
1. Re-check the connector's available Supabase account links and project list.
2. If SajiloHub is still missing, diagnose connector account refresh/relink issue; do not perform database operations.
3. Once exact ref `jmxmtavjfyfgkktpqcuq` appears, inspect project metadata and existing schemas/tables/policies/functions/migrations read-only.
4. Only after inspection, plan safe SQL migrations. Never run destructive or unreviewed SQL.

## Immediate development roadmap
1. Verify current GitHub main branch and latest files.
2. Check the front-end shell in browser/deployment; fix genuine issues only.
3. Add a proper app structure (separate JS/CSS/modules) without breaking the current navigation.
4. Solve the exact Supabase connector visibility issue.
5. Inspect existing SajiloHub database before any schema creation.
6. Implement organization registration + tenant-safe database policies.
7. Implement authentication and secure member identity.
8. Implement system catalog, system provisioning, dashboard routing and permission engine.
9. Add offline storage/outbox/idempotent sync/conflict resolution.
10. Add Messenger, devices, audit, backups and release management.
11. Test mobile, desktop, multi-organization isolation, offline retries and regression paths.

## Non-negotiable project rules
- Work only in `Kul1965/SajiloHub` unless the owner explicitly asks otherwise.
- Do not touch Food Cart, Billing-2POS, Billing-3POS, All-in-One-app, BP-Marketplace or any other existing project.
- Inspect the actual current code before editing. Do not make speculative fixes.
- Keep already-working features; make small, reversible changes and verify after each commit.
- Do the coding, testing and GitHub commits directly; the owner is non-technical and should not be asked to write code.
- Do not claim work is finished unless verified.
- Never expose secrets or place service-role keys in browser code.
- Use simple conversational Nepali/Hinglish, one step at a time.

## Suggested first message in the new chat
“Continue SajiloHub from this handoff. First inspect the current GitHub main branch and the Supabase connector status. Do not touch any other project. Tell me the next safe step and continue the work yourself.”


## Approved dashboard architecture decision (2026-12-28)

**Shared Dashboard + System-specific Custom Dashboard** is the approved model.

- Provide reusable shared dashboard templates for common roles/workflows, and allow additional custom dashboards designed for individual systems.
- **Only Platform Admin may create, define, publish or add dashboards** to the platform/dashboard catalog.
- Organization Owner can select/activate already-published dashboards available to their organization/system and assign staff access/permissions within their organization. Owner cannot create dashboards or change platform-wide definitions.
- Dashboard visibility does not grant permission. Enforce each action and data query server-side using effective permissions.
- Preserve strict organization and system data boundaries.
- Dashboard lifecycle changes follow Platform Admin testing/approval, pilot and staged rollout with compatibility and recovery safeguards. Deactivation must not delete business records or history.
- Implement the creation restriction in trusted backend authorization, not only by hiding a UI button.

This decision is approved product architecture and must be carried into the dashboard catalog, data model, permission engine, UI and tests.


## Architecture map and current development session (2026-12-28)

- New detailed architecture map: `docs/ARCHITECTURE_MAP.md` (commit `67fefa639a9e94fd3f2b0e13bf46f0e3a033bd74` on branch `architecture/business-branch-foundation`).
- Explicit business hierarchy: one Organization can have multiple Businesses; each Business can have multiple Branches. An organization may begin with one business/branch and expand later without creating a new tenant.
- System entitlements are organization-level; module settings and operational data may be scoped to business and/or branch as required by that system.
- User access can be organization-wide, business-scoped or branch-scoped, always constrained by active organization membership and server-side permissions.
- Shared dashboard templates plus system-specific custom dashboards remain approved. Only Platform Admin may create/publish dashboard definitions; organization owners can activate available dashboards and assign scoped access.
- A safe feature branch was created from current main: `architecture/business-branch-foundation`. No changes have been made to main.

### Supabase connector status rechecked
- Exact SajiloHub project ref remains `jmxmtavjfyfgkktpqcuq`.
- The available connector accounts still list only the unrelated projects `demo2-workspace`, `FOOD_CART_DB`, `All-in-One-app` and `BP-Marketplace-India`.
- Do not use any of those projects as a substitute. No Supabase schema or data was changed.
- Backend coding/migrations that depend on the real schema remain blocked until the exact SajiloHub project becomes visible. Continue safe GitHub-side work only; once visible, inspect its existing schema read-only before preparing or applying migrations.


## Responsive app UI refresh (2026-12-28)

- Redesigned `index.html` into a more polished, app-like responsive dashboard while retaining the five existing navigation destinations: Overview, Organizations, Systems, Dashboards and Settings.
- Added a compact desktop sidebar, sticky workspace header, mobile bottom navigation, responsive feature cards, hero area, roadmap panel and clear setup-status messaging.
- This is still a front-end shell. It does not claim that login, organizations, system records or Supabase data are live.
- UI commit: `ebed51a34ded566332bfbf773b1c59bc27531f59` on `architecture/business-branch-foundation`.
- Verified by fetching the committed file and checking: JavaScript syntax parses; mobile viewport and responsive breakpoint exist; all five navigation destinations remain; keyboard focus styling exists; setup status remains explicit.
- No browser/device end-to-end test or deployed GitHub Pages verification has been performed yet.
