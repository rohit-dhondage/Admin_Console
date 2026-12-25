# VOICE Sadhana Developer (Admin) Web Console — Project Rules

This is a **NEW, SEPARATE Flutter Web application** exclusively for the project
developer/administrator operating `/api/v1/admin/**`.

- **Isolation:** Never import from or reference `sadhna_tracker/` or `api-contract/`.
- **Contract (read-only):** `../admin-openapi.yaml` (v0.5.0). Never edit anything
  outside this project folder. If a contract detail conflicts or is missing,
  choose the most conservative option, mark `TODO(contract)` in code, and
  document it in `docs/OPEN_QUESTIONS.md`.

## Tech Stack
- Flutter Web (latest stable), Dart 3.14+
- Riverpod 3 (`Notifier` style — **no** `riverpod_annotation`)
- `go_router`, `dio`, `freezed` + `json_serializable` (models only), `intl`
- Config via `--dart-define`: `USE_MOCK` (default `true`),
  `ADMIN_API_BASE_URL` (default `http://localhost:8080/api/v1`).

## Folder Structure
- `lib/core/{config,network,error,theme,utils,widgets}`
- `lib/features/<feature>/{data,domain,presentation}`
- Assumed response models live in ONE file per feature under `data/models/`,
  marked `ASSUMED SHAPE - TODO(contract)`, parsing defensively (nullable fields,
  ignore unknown keys, never crash on missing keys).

## Non-Negotiable Security Rules
1. **In-memory tokens ONLY.** Never use `localStorage`, `sessionStorage`,
   cookies, or `flutter_secure_storage`. A page reload requires a new login.
2. **Two-step auth:** `POST /admin/auth/login` -> `POST /admin/auth/mfa/verify`
   (6-digit TOTP). Handle `401` and `423` (locked after 5 failed attempts).
3. **Single-flight refresh interceptor:** Auth endpoints bypass the 401
   interceptor. Access = 15 min, refresh = 12 hr. Refresh failure clears memory
   and redirects to `/login`.
4. **Idle timeout:** Sign out after 15 minutes of inactivity with a clear
   "signed out for inactivity" message.
5. **Logout:** Call `POST /admin/auth/logout` with the refresh token, then clear
   memory.
6. **Zero sensitive logging:** Never log tokens, passwords, TOTP codes, or
   request bodies.
7. **Mandatory confirmations & reasons:** Every destructive/decision action
   requires a confirmation dialog. Override decisions require `reason >= 10`
   chars; all other reason fields require `reason >= 5` chars. Submit stays
   disabled until valid.
8. **Forbidden UI:** No impersonation, no editing or unlocking Sadhana scores,
   no OTP or password-hash viewing, and no audit-log editing or deletion.
