# VOICE Sadhana Developer (Admin) Web Console

Standalone Flutter Web application used strictly by the project developer to
operate `/api/v1/admin/**`. Kept completely separate from the mobile app and
the mobile API contract.

- **Contract source (read-only):** `../admin-openapi.yaml` (`v0.5.0`)
- **Open questions & assumed shapes:** [docs/OPEN_QUESTIONS.md](docs/OPEN_QUESTIONS.md)
- **Project rules:** [AGENTS.md](AGENTS.md)

## Features & Screens

1. **Login (`/login`)** — Two-step email + password (`POST /admin/auth/login`)
   followed by 6-digit TOTP MFA (`POST /admin/auth/mfa/verify`). Handles `401`
   and `423` account lockout.
2. **Dashboard (`/dashboard`)** — System health summary: pending requests by
   type and age, centres without Head Preacher, centres without Active IM, and
   last background job status. Shows `—` when a field is omitted.
3. **Centres (`/centres`)** — List centres with Head Preacher status, create
   (`code` 2–10 chars, name, city), edit, deactivate/reactivate (confirmed), and
   assign/transfer Head Preacher (`reason >= 5`).
4. **Requests (`/requests`)** — Filter by type (all 7 contract types), status,
   `centreId`, and `olderThanDays`. Inspect detail and submit override decision
   (`APPROVE` / `REJECT`, `reason >= 10`, optional Emergency override warning
   that it is audited and notifies bypassed approvers). Handles `409` conflicts.
5. **Users (`/users`)** — Search, inspect details, suspend, reactivate,
   deactivate/anonymise, force logout, admin-assisted mobile change, and promote
   to `PREACHER` (blocked for active IMs).
6. **Counsellor Reassignment (`/counsellor-reassignments`)** — Bulk move
   counselees from one counsellor to another with mandatory `reason >= 5` and
   confirmation summary.
7. **App Config (`/app-config`)** — Edit `minimumAppVersion` (semver),
   `maintenanceMode` (loud warning banner — blocks every app user), and
   `maintenanceMessage`, with confirmation dialog before saving.
8. **Audit Log (`/audit-logs`)** — Strictly read-only, append-only log table
   with filters (`actor`, `action`, `entityType`) and pagination. No edit or
   delete actions exist.

## Security Guarantees

- Access and refresh tokens are kept **strictly in memory only** (never
  `localStorage`, `sessionStorage`, cookies, or `flutter_secure_storage`). A
  page reload requires a fresh email + password + TOTP login.
- Single-flight token refresh on `401` (`POST /admin/auth/refresh`); all
  `/admin/auth/*` endpoints bypass the refresh interceptor.
- 15-minute inactivity timeout logs out and redirects to `/login?reason=idle`.
- Logout revokes the refresh token via `POST /admin/auth/logout` and clears
  memory.
- Zero logging of tokens, passwords, TOTP codes, or request bodies.
- Every destructive or decision action requires confirmation and enforces
  contract minimum reason lengths (`>= 10` for overrides, `>= 5` otherwise).
- No impersonation, no Sadhana score editing/unlocking, no OTP/password-hash
  viewing, and no audit-log modification.

## Run Commands

### Mock mode (default — `USE_MOCK=true`)
In mock mode, any valid email + password (>= 8 chars) and TOTP code `123456`
sign in. Entering `locked@admin.local` (or 5 failed logins) triggers `423`.

```powershell
flutter run -d chrome --web-port 5173 --dart-define=USE_MOCK=true
```

### Live backend mode (`USE_MOCK=false`)

```powershell
flutter run -d chrome --web-port 5173 --dart-define=USE_MOCK=false --dart-define=ADMIN_API_BASE_URL=http://localhost:8080/api/v1
```

## Verification

```powershell
flutter analyze --no-pub
flutter test --no-pub
```
