# QAMVIO local account ↔ Supabase Auth linking design

Date: 2026-12-04
Status: staged implementation — local re-authentication and authenticated mock Edge Function invocation are wired in the app. Business membership enforcement, applied-migration verification, and live-provider integration remain separate release gates.

## 1. Current verified behavior

- QAMVIO sign-in is local/offline in `LocalAuthService`.
- Local account records are stored in Flutter secure storage under `qamvio_auth_v2`.
- Each local user has a random account ID, login ID, local role, password-wrapped database key (DEK), and recovery-code-wrapped DEK.
- Passwords are used to derive local wrapping keys; the local service does not authenticate against Supabase.
- Supabase initialization in `main.dart` is for encrypted cloud backup only.
- The payment mock Edge Function uses Supabase Auth `getUser()` and therefore requires a real, valid Supabase Auth bearer session.

**Conclusion:** a local Admin/Manager role is not a Supabase identity and must never be accepted as server authorization. Do not fabricate JWTs, send local passwords/recovery codes to Supabase, or treat the publishable key as a user session.

## 2. Security goals and non-goals

Goals:
- Keep local/offline login available when the network is absent.
- Establish a separately verified Supabase Auth identity for cloud and server API access.
- Bind that identity to a QAMVIO business membership on the server.
- Require explicit user consent and proof of control of both the local account and remote identity.
- Support new-device restore without transferring plaintext passwords, recovery codes, or raw DEKs.
- Keep authorization decisions server-side and tenant-scoped.

Non-goals:
- Do not convert the local password into a Supabase password.
- Do not silently create remote accounts from local login IDs.
- Do not make local role labels authoritative for online actions.
- Do not enable real payment processing.

## 3. Proposed linking flow

### Step A — local re-authentication
1. User signs in locally as the business owner/admin.
2. Before linking, prompt for the current local password and verify it locally using `LocalAuthService.verifyCurrentCredentials`. This helper verifies the password-wrapped DEK against the currently unlocked DEK, zeroes the temporary unwrapped key, and does not change the active session, password, or recovery code.
3. Explain that the remote account is separate and is used for cloud identity, membership, and online features.
4. Do not proceed if the local user is inactive or is not authorized by the business owner policy.

### Step B — verify remote identity
1. Reuse the existing `CloudAccount.signIn` Supabase Auth flow already used by encrypted cloud backup. It derives a separate cloud password from the local password; the raw local password, local KEK, recovery code, and DEK are not sent to Supabase.
2. Require the existing Supabase Auth account to be confirmed where the project requires email/phone confirmation. A typed email/mobile value alone is not proof of ownership.
3. The Flutter Supabase SDK manages the authenticated session. Never write access/refresh tokens to ordinary preferences, logs, crash reports, or the SQL database.
4. The Payment Hub now re-verifies the local password and then calls `CloudAccount.signIn` before invoking the mock Edge Function. Keep local sign-in functional if remote auth fails or is cancelled.
5. Do not create a second OTP identity-linking system unless a later product decision explicitly requires a separate identity provider.

### Step C — server-side account/business binding
1. After a valid Supabase session exists, call a narrowly scoped authenticated RPC to create or retrieve the identity link for the current `auth.uid()`.
2. The server must check that the caller is an owner/admin member of the selected business. Do not trust a client-supplied role.
3. Use a server-generated immutable link ID and enforce uniqueness for both the Supabase user and the QAMVIO local account/business mapping. Define whether one remote identity may own multiple businesses and whether a local account can belong to more than one business before implementing schema.
4. Record an audit event containing actor, business, action, timestamp and outcome, but never tokens or credentials.
5. Reject attempts to claim an existing link or business without an authorized invitation/transfer process.

### Step D — device change and recovery
1. On a new device, verify the Supabase identity first.
2. Download only the encrypted backup belonging to the authenticated business/user.
3. Verify backup metadata and integrity, then require the local recovery code to unwrap the DEK locally.
4. Restore encrypted database and local account envelopes; do not send the recovery code or DEK to Supabase.
5. Require an explicit confirmation before replacing any existing local database.
6. If the recovery code is lost, remote account recovery alone cannot decrypt the existing encrypted database. Explain this clearly; never promise that an email/phone reset can recover encrypted business data.

## 4. Server authorization rules

- All protected Edge Functions must validate the bearer token with Supabase Auth `getUser()`.
- Every tenant-owned query must include a server-verified `business_id` scope and RLS policy.
- Check membership roles using `qamvio_has_business_role` or an equivalent reviewed server-side predicate.
- Never authorize based on Flutter route visibility, local `UserRole`, user-supplied `user_id`, business name, or a client-provided role string.
- Membership invitation, role change, revocation and business ownership transfer require audited server-side functions with one-time expiring invitation tokens; store only token hashes.
- A revoked membership must lose online access immediately, even if the local app remains usable offline. Offline access is a local-device policy, not remote authorization.

## 5. Data handling prohibitions

Never upload or log:
- local password or password-derived KEK;
- recovery code or recovery-code-derived KEK;
- raw database DEK or plaintext database;
- Supabase access/refresh tokens;
- provider API keys, wallet PINs, or payment credentials.

Never use a service-role key in Flutter, browser/PWA code, or a public repository. Service-role operations belong only in trusted server environments.

## 6. Required implementation and test gates

### Local authentication tests
- `verifyCurrentCredentials` helper is implemented; add platform-backed tests for correct password success, incorrect password failure, lockout behavior, and unchanged session/key state before enabling the linking UI.
- Re-authentication does not change session, rotate recovery code, or expose key material.
- Inactive local accounts cannot initiate linking.
- Offline login remains available when Supabase is unreachable.

### Supabase Auth tests
- Unverified email/phone cannot create a link.
- Missing, expired, malformed, or revoked JWT is rejected.
- A valid session identifies only the caller returned by `auth.uid()`.
- Session persistence and logout work on Android and Chrome/PWA without storing tokens in plaintext app preferences.

### Tenant authorization tests
- User A cannot read or write Business B records without membership.
- Cashier/viewer cannot invoke owner/admin operations.
- Revoked membership is denied immediately.
- Duplicate linking and invitation replay are rejected.
- Invitation tokens expire, are single-use, and are stored hashed.
- Every membership mutation creates an audit event.

### Restore tests
- A correct recovery code restores the encrypted backup.
- A wrong recovery code fails without replacing local data.
- Corrupt, truncated, stale, or cross-business backup is rejected.
- A lost recovery code is not bypassed by Supabase password reset.

### Release gate
Do not wire the Flutter payment screen to the Supabase Edge Function until all tests above pass in a disposable Supabase project, the migrations are applied and reviewed there, and the app has a real authenticated session plus verified business membership. The endpoint remains mock-only. Live payment integration has a separate provider/legal/security gate.

## 7. Open product decisions before schema freeze

- Is one QAMVIO installation/account intended to own one business or multiple businesses?
- Can a single Supabase identity administer multiple businesses?
- Does a business owner invite team members by email, phone, or both?
- Which identity providers (email OTP, phone OTP) are actually enabled and reliable for the target countries?
- What is the support and ownership-transfer process if the original owner loses access?

These decisions must be resolved before adding permanent identity-link and invitation tables.
