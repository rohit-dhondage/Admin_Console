# Open Questions & Contract Notes (Admin Web Console v0.5.0)

> Source reviewed: `../admin-openapi.yaml` (read-only, v0.5.0).

## 1. Missing Companion Document
- `contract/ADMIN_RULES.md` was **not present** in `C:\project\admin-console\`
  when this project was created (only `admin-openapi.yaml` exists). All
  security and business rules from the project brief are enforced as-is. Please
  share `ADMIN_RULES.md` so any extra backend rules can be verified.

## 2. Undocumented Admin Auth Flows (Intentionally Not Built)
1. **First-time TOTP enrolment:** `admin-openapi.yaml` does not define an
   endpoint to generate/confirm the authenticator QR/secret for a new admin
   account.
2. **Admin password reset:** No forgot-password / reset-password endpoint is
   defined.
3. **Obtaining `verificationToken` for `POST /admin/users/{id}/change-mobile`:**
   The schema requires `{ newMobileNumber, verificationToken, reason }`, but no
   admin-side OTP request/verify endpoint is defined. The console accepts an
   already-issued `verificationToken` string and clearly warns that the new
   number must be OTP-verified first.

## 3. Token Storage Decision (Security)
- Access and refresh tokens are kept **strictly in memory only** (never in
  `localStorage`, `sessionStorage`, cookies, or `flutter_secure_storage`) to
  reduce XSS exfiltration risk on a privileged developer console.
- **Trade-off:** A browser refresh or tab close clears the session and requires
  a full email + password + TOTP login.

## 4. Missing Response Schemas & Conventions (`TODO(contract)`)
`admin-openapi.yaml` v0.5.0 defines request schemas only and omits response
schemas, wrapper envelopes, pagination definitions, and error schemas.
This console assumes the following shared backend conventions:
- **Success wrapper:** `{ "success": true, "message": "...", "data": ..., "meta": null | { "page", "size", "totalElements", "totalPages" } }`
- **Error format:** RFC 9457 `application/problem+json` with `{ type, title, status, detail, instance, code, errors: [{ field, message }] }`
- **Pagination query params:** `page` (default `0`), `size` (default `20`, max `100`)
- All response models live in ONE file per feature under `data/models/`,
  annotated `ASSUMED SHAPE - TODO(contract)`, with defensive parsing
  (nullable fields, unknown keys ignored, never crash on missing keys).

### Specific Response Shapes to Confirm with Backend
1. `POST /admin/auth/login` -> `{ challengeToken, expiresAt? }`
2. `POST /admin/auth/mfa/verify` & `POST /admin/auth/refresh` -> `{ accessToken, refreshToken, expiresInSeconds?, admin? }`
3. `GET /admin/me` -> `{ id, email, fullName?, roles?, lastLoginAt? }`
4. `GET /admin/dashboard` -> pending request counts by type & age, centres without Head Preacher, centres without IM, last job status
5. `GET/POST/PATCH /admin/centres` & `head-preacher` -> `{ id, code, name, city, active, headPreacherId?, headPreacherName?, hasHeadPreacher?, hasActiveIm?, memberCount?, updatedAt? }`
6. `GET /admin/requests` & `GET /admin/requests/{type}/{id}` -> `{ id, type, status, centreId?, centreName?, requesterName?, summary?, ageDays?, overrideAllowed?, overrideReason?, overrideReasons?, createdAt?, updatedAt?, decidedAt?, decidedBy?, decisionReason?, payload? }`
7. `GET /admin/users` & `GET /admin/users/{id}` -> `{ id, uniqueId?, fullName?, email?, mobileNumber?, role?, isIm?, accountStatus?, residenceStatus?, centreId?, centreName?, groupName?, counsellorId?, counsellorName?, createdAt?, lastLoginAt? }`
8. `POST /admin/counsellor-reassignments` -> `{ reassignedCount?, fromCounsellorId?, toCounsellorId?, message? }`
9. `GET/PUT /admin/app-config` -> `{ minimumAppVersion, maintenanceMode, maintenanceMessage?, updatedAt?, updatedBy? }`
10. `GET /admin/audit-logs` -> `{ id, timestamp?, actor?, action?, entityType?, entityId?, reason?, emergency?, summary?, metadata? }`
11. `423` lockout body (e.g. `lockedUntil` or `Retry-After` header if sent).
12. `429` rate-limit `Retry-After` header format (seconds vs HTTP date).
