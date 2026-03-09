# LOST & FOUND SYSTEM
## Rwanda
**Full Implementation Plan & Architecture Document**

| Field | Value |
|---|---|
| Project | Rwanda Lost & Found System |
| Stack | Flutter (Web + Mobile) + Node.js Express + SQLite/MySQL |
| Notifications | Twilio Voice & SMS + Nodemailer Email |
| Auth | JWT (Node.js) |
| File Storage | Local Server Upload Folder (Cloudflare CDN Cache) |
| Theme | Light — Teal-Blue (`#1A6B8A`) + Amber accent (`#F5A623`) |
| Document | v1.0 — Full Architecture & Implementation Plan |

---

## 1. PROJECT OVERVIEW

The Rwanda Lost & Found System is a multi-platform application designed to manage found items — from sensitive government documents (National IDs, Passports, Driving Licences) to general items (wallets, phones, bags). It connects finders (staff) with owners through automated notifications, OTP-based verification, and a full audit trail.

The system operates on three surfaces simultaneously:

- **Staff Mobile App (Flutter)** — field staff record found items, trigger notifications, verify and release.
- **Web Admin/Supervisor Panel (Flutter Web)** — admin users manage users and registry imports, while supervisors approve sensitive releases, review cases, and view reports.
- **Public Portal (Flutter Web)** — citizens search for their lost items and submit claims.

Because Rwanda currently has no official government API for verifying national IDs or passports, the system implements a **People Registry** database that acts as the internal reference. This registry can be pre-populated via bulk import from institutional data or populated on the spot by staff when an owner visits.

---

## 2. TECHNOLOGY STACK

| Layer | Technology | Purpose |
|---|---|---|
| Frontend (Mobile) | Flutter (Android / iOS) | Staff mobile app — case creation, photo upload, case management |
| Frontend (Web) | Flutter Web | Admin/Supervisor panel and Public portal (citizens) |
| Backend API | Node.js + Express | All business logic, auth, matching engine, Twilio integration |
| Database | SQLite (default) / MySQL (switchable via `.env`) | Persistent data storage — all 6 core tables |
| Auth | JWT (`jsonwebtoken`) | Role-based access: Staff / Supervisor / Admin / Public |
| Voice & SMS | Twilio Programmable Voice + Twilio Verify | Auto voice call to owner + OTP delivery for verification |
| Email | Nodemailer (SMTP / Gmail) | Email notification for sensitive documents with pickup instructions |
| File Storage | Local `/uploads` folder on server | Document images cached & served via Cloudflare CDN |
| CDN / Cache | Cloudflare (free tier) | Caches `/uploads` static files for fast delivery, reduces server load |

---

## 3. WHY A BACKEND SERVER IS MANDATORY

Flutter is a UI framework — it cannot securely implement the following without a server:

- Storing and querying the database (People Registry matching, case management).
- Keeping Twilio API keys and SMTP credentials secret — embedding them in Flutter exposes them to reverse engineering.
- Implementing role-based access control — client-side role checks are trivially bypassed.
- Writing tamper-proof audit logs — logs must be written server-side to be trustworthy.
- Processing file uploads and enforcing storage limits.
- Running the OTP / Twilio Verify flow — the server must proxy these requests.

The Flutter apps (mobile and web) communicate with the Node.js Express backend via HTTPS REST API calls. The server is the single source of truth for all data and logic.

---

## 4. SYSTEM ARCHITECTURE OVERVIEW

**Architecture Layers (Top to Bottom):**

| Layer | Components & Responsibilities |
|---|---|
| Client Layer | Flutter Staff Mobile App (Android/iOS), Flutter Web Admin/Supervisor Panel, Flutter Web Public Portal. All communicate via HTTPS REST. |
| API Gateway | Node.js Express server — single entry point. Handles routing, JWT middleware, role checks, rate limiting, request validation. |
| Business Logic | Matching Engine (People Registry lookup), Notification Orchestrator (Twilio + Nodemailer), Case State Machine (status transitions), OTP Manager, Inventory Ledger Service, Audit Logger. |
| Data Layer | Knex.js (SQL query builder) sits between Express and the DB. Env variable `DB_TYPE=sqlite` (default) or `DB_TYPE=mysql` swaps the driver. Same migration files work for both. |
| Storage | SQLite file (dev / small deployment) or MySQL server (production). `/uploads` folder served as static files behind Cloudflare CDN. |
| External Services | Twilio Programmable Voice (auto-call owner), Twilio Verify (OTP), Nodemailer SMTP (email), Cloudflare (CDN for uploads). |

**Data Flow Summary:**

1. Staff creates a found case via Flutter app → `POST /cases` to Express server.
2. Server queries People Registry → if `document_number` matches → `status = MATCHED`.
3. Server triggers Twilio Voice Call + SMS + optional Email to owner.
4. Server logs notification in Notifications table and updates case status to `NOTIFIED`.
5. Owner visits public portal → searches by document number or reference code.
6. Owner submits claim → `POST /public/cases/{id}/claim`.
7. Twilio Verify sends OTP to owner's phone. Owner verifies → status = `VERIFIED`.
8. Staff confirms handover → `POST /cases/{id}/resolve` → status = `RESOLVED`.
9. Inventory Ledger records `OUT` entry. Audit Log records the resolution.

---

## 5. DATABASE DESIGN — ALL TABLES

### 5.1 People Registry

The People Registry is the core reference table that replaces a live government API. It stores official document numbers alongside owner contact details. It is flexible — it holds any official document type, not just National IDs. Records can be added by bulk import (CSV/Excel from institutional data) or on-the-spot by staff when an owner arrives and is not yet in the system.

| Column | Type | Description |
|---|---|---|
| id | INTEGER PK | Auto-increment primary key |
| document_number | VARCHAR(100) | The actual ID/passport/licence number. Unique. Indexed for fast lookup. |
| document_type | ENUM / VARCHAR | `NATIONAL_ID \| PASSPORT \| DRIVING_LICENCE \| STUDENT_CARD \| BANK_CARD \| OTHER` |
| full_name | VARCHAR(255) | Owner's full legal name. |
| phone | VARCHAR(20) | E.164 format (e.g. `+250788123456`). Used for Twilio Voice + OTP. |
| email | VARCHAR(255) | Optional. Used by Nodemailer for sensitive document notifications. |
| registered_by | INTEGER FK | `staff_id` who added the record (null for bulk import). |
| source | VARCHAR(50) | `BULK_IMPORT \| MANUAL \| SELF_REGISTERED` — tracks how the entry was created. |
| created_at | TIMESTAMP | Auto-set on insert. |
| updated_at | TIMESTAMP | Auto-updated on change. |

**People Registry Rules:**

- `document_number + document_type` together form a unique compound index.
- A person may have multiple records if they hold a National ID and a Passport (different `document_type`s).
- Bulk import endpoint: `POST /admin/registry/import` — accepts CSV with columns: `document_number`, `document_type`, `full_name`, `phone`, `email`.
- On-the-spot registration: Staff uses a form in the mobile app → `POST /admin/registry` — creates a single record.

### 5.2 Found Cases

Every found item creates one row in this table. The `status` column drives the entire workflow state machine.

| Column | Type | Description |
|---|---|---|
| id | INTEGER PK | Auto-increment primary key |
| reference_code | VARCHAR(20) | System-generated unique code (e.g. `RWF-2024-00123`). Shown publicly for tracking. |
| category | ENUM / VARCHAR | `SENSITIVE_DOCUMENT \| GENERAL_ITEM` — determines workflow path. |
| item_type | VARCHAR(100) | `NATIONAL_ID \| PASSPORT \| DRIVING_LICENCE \| BANK_CARD \| STUDENT_CARD \| WALLET \| BAG \| PHONE \| KEYS \| GLASSES \| OTHER` |
| document_number | VARCHAR(100) | Filled for sensitive docs. Used to query People Registry. `NULL` for general items. |
| title | VARCHAR(255) | Short title for the case (e.g. “Blue wallet with MTN card inside”). |
| description | TEXT | Full detailed description. For general items: color, brand, unique marks, contents. Used for ownership verification. |
| district | VARCHAR(100) | Rwandan district where item was found. |
| sector | VARCHAR(100) | Rwandan sector within the district. |
| pickup_point_name | VARCHAR(255) | Name and address of office where owner collects the item. |
| found_date | DATE | Date when the item was physically found. |
| status | ENUM / VARCHAR | Current case status (see Section 6 — Status State Machine). |
| matched_person_id | INTEGER FK | FK → People Registry id. Set when a match is found. |
| photo_path | VARCHAR(500) | Relative path to uploaded photo in `/uploads` folder. Served via CDN. |
| created_by | INTEGER FK | FK → Staff user who created the case. |
| resolved_by | INTEGER FK | FK → Staff user who resolved the case. `NULL` until resolution. |
| created_at | TIMESTAMP | Auto-set on insert. |
| updated_at | TIMESTAMP | Auto-updated on any change. |

### 5.3 Claims Table

| Column | Type | Description |
|---|---|---|
| id | INTEGER PK | Auto-increment primary key |
| case_id | INTEGER FK | FK → Found Cases id. |
| claimer_name | VARCHAR(255) | Name submitted by the person claiming the item. |
| claimer_phone | VARCHAR(20) | Phone number for OTP delivery and contact. |
| proof_answers | JSON / TEXT | Claimant's answers to ownership verification questions (color, brand, contents). Stored as JSON. |
| otp_verified | BOOLEAN | `TRUE` when Twilio Verify OTP check passes. |
| status | ENUM / VARCHAR | `PENDING \| APPROVED \| REJECTED`. |
| supervisor_approved_by | INTEGER FK | For sensitive docs — FK to supervisor who approved the release. `NULL` for general items. |
| created_at | TIMESTAMP | When claim was submitted. |

### 5.4 Notifications Table

| Column | Type | Description |
|---|---|---|
| id | INTEGER PK | Auto-increment primary key |
| case_id | INTEGER FK | FK → Found Cases id. |
| channel | ENUM | `VOICE \| SMS \| EMAIL` — which delivery method was used. |
| recipient | VARCHAR(255) | Phone number or email address that was notified. |
| message | TEXT | Full message content sent. For Voice: TTS script text. |
| twilio_sid | VARCHAR(100) | Twilio message or call SID for tracking and status callbacks. |
| status | ENUM | `SENT \| DELIVERED \| FAILED` — updated via Twilio webhook callback. |
| sent_at | TIMESTAMP | When the notification was dispatched. |

### 5.5 Audit Log Table

| Column | Type | Description |
|---|---|---|
| id | INTEGER PK | Auto-increment primary key |
| user_id | INTEGER FK | Which user performed the action. `NULL` for public/system actions. |
| case_id | INTEGER FK | Which case was affected. `NULL` for non-case actions (e.g. login). |
| action | VARCHAR(100) | E.g. `CASE_CREATED \| NOTIFICATION_SENT \| OTP_VERIFIED \| CASE_RESOLVED \| USER_LOGIN \| REGISTRY_ADDED`. |
| details | JSON / TEXT | Contextual data snapshot (e.g. old status → new status, which channel was notified). |
| ip_address | VARCHAR(50) | Client IP for security analysis. |
| timestamp | TIMESTAMP | Exact UTC time of the action. Immutable — no updates allowed. |

### 5.6 Inventory Ledger Table

Tracks sensitive document movement like a stock register. Every time a sensitive item arrives (found), an `IN` entry is written. Every time it is returned, an `OUT` entry is written. The difference between `IN` and `OUT` is what is currently in storage.

| Column | Type | Description |
|---|---|---|
| id | INTEGER PK | Auto-increment primary key |
| case_id | INTEGER FK | FK → Found Cases id. |
| movement_type | ENUM | `IN` (item received into storage) \| `OUT` (item released to owner). |
| handled_by | INTEGER FK | FK → Staff user who performed the movement. |
| notes | TEXT | Optional notes (e.g. “minor physical damage noted on arrival”). |
| timestamp | TIMESTAMP | When the movement occurred. |

### 5.7 Users Table (Staff / Supervisors / Admins)

| Column | Type | Description |
|---|---|---|
| id | INTEGER PK | Auto-increment primary key |
| full_name | VARCHAR(255) | Staff member full name. |
| email | VARCHAR(255) | Login email — unique. |
| password_hash | VARCHAR(255) | `bcrypt`-hashed password. |
| role | ENUM | `STAFF \| SUPERVISOR \| ADMIN`. |
| district | VARCHAR(100) | Which district this staff member operates in. Used to scope their case view. |
| is_active | BOOLEAN | Soft-disable accounts without deleting. |
| created_at | TIMESTAMP | Account creation timestamp. |

---

## 6. CASE STATUS STATE MACHINE

Every found case moves through a defined sequence of statuses. Transitions are enforced server-side — a client cannot skip states.

| Status | Trigger | Meaning |
|---|---|---|
| UNMATCHED | Case created | Item found and recorded. No match found in People Registry (or general item with no doc number). |
| MATCHED | Registry lookup succeeds | Document number found in People Registry. Owner name and phone retrieved. Notification queued. |
| NOTIFIED | Twilio call/SMS sent | Voice call (and SMS/email if applicable) has been dispatched to the owner. |
| CLAIM_SUBMITTED | Owner submits claim | Public portal claim form received. OTP sent to claimant's phone. |
| VERIFIED | OTP confirmed | Claimant's OTP matches. Identity confirmed. For sensitive docs: awaiting supervisor approval. |
| READY_FOR_PICKUP | Supervisor approves (sensitive) or auto (general) | Item cleared for handover. Staff can release to owner. |
| RESOLVED | Staff marks as returned | Item physically handed over. `OUT` entry written to Inventory Ledger. Case closed. |
| ESCALATED | Manual escalation by supervisor | Disputed case or failed verification — needs manual investigation. |
| ARCHIVED | Auto after 90 days unresolved | Case aged out. Item may be disposed of per policy. |

---

## 7. NOTIFICATION SYSTEM — TWILIO + NODEMAILER

### 7.1 Voice Call (Twilio Programmable Voice)

When a sensitive document is matched, the server triggers a Twilio outbound voice call to the owner's phone number. The call uses Text-to-Speech (TTS) via TwiML to deliver a message in the owner's language.

**TTS Script Template (English):**

```text
"Hello [Full Name]. Your [document type] with number ending in [last 4 digits] has been found at [District], [Sector]. Please visit [Pickup Point Name] to collect it. Thank you."
```

- The Twilio Call SID is saved in the Notifications table for tracking.
- Twilio webhook callbacks update the notification status (`DELIVERED / FAILED`) automatically.
- If the call fails, the system automatically falls back to SMS.

### 7.2 SMS (Twilio SMS)

- Sent alongside or as fallback to the voice call.
- Contains the reference code, pickup point, and a short URL to the public portal.
- SMS is always sent for general items when the owner's phone is known.

### 7.3 Email (Nodemailer)

- Sent only for sensitive documents (Passport, Driving Licence, Bank Card, Student Card) when email exists in People Registry.
- Contains a formatted HTML email with the reference code, item type, pickup instructions, and a link to the public portal.
- Transport: Gmail SMTP or any SMTP server configured via `.env` variables.
- SMTP credentials (`host`, `port`, `user`, `password`) are environment variables — never in code.

### 7.4 OTP Verification (Twilio Verify)

- Used at two points: when owner submits a claim, and when staff releases a sensitive document.
- Server calls Twilio Verify API → sends 6-digit OTP to owner's phone via SMS.
- Owner enters OTP in Flutter app/portal → server verifies with Twilio → marks `otp_verified = true` in Claims table.
- For sensitive document release: a second OTP round is required at the counter before handover.

---

## 8. COMPLETE API ENDPOINTS REFERENCE

| Method | Endpoint | Access | Description |
|---|---|---|---|
| POST | `/auth/login` | Public | Staff login. Returns JWT token. |
| POST | `/auth/refresh` | Auth | Refresh JWT token. |
| POST | `/auth/logout` | Auth | Invalidate token. |
| POST | `/cases` | Staff | Create a new found case. Triggers registry match automatically. |
| GET | `/cases` | Staff | List cases. Filterable by status, district, sector, item_type. |
| GET | `/cases/:id` | Staff | Get full case details. |
| PATCH | `/cases/:id` | Staff | Update case fields (description, pickup point, etc.). |
| POST | `/cases/:id/notify` | Staff | Manually trigger/re-trigger Voice + SMS + Email notification. |
| POST | `/cases/:id/verify` | Staff | Mark owner identity as manually verified (in-person check). |
| POST | `/cases/:id/resolve` | Staff | Mark case as `RESOLVED`. Writes `OUT` to Inventory Ledger. Writes Audit Log. |
| POST | `/cases/:id/escalate` | Staff | Escalate disputed case to supervisor. |
| GET | `/cases/:id/audit` | Supervisor | Full audit trail for a specific case. |
| POST | `/cases/:id/photo` | Staff | Upload item photo. Stored in `/uploads` folder. Path saved in case. |
| GET | `/admin/registry` | Supervisor | List People Registry entries. |
| POST | `/admin/registry` | Staff | Add a single person to the registry (on-the-spot registration). |
| POST | `/admin/registry/import` | Admin | Bulk import from CSV file. |
| PATCH | `/admin/registry/:id` | Staff | Update a registry entry (correct phone, email, etc.). |
| POST | `/cases/:id/claims/approve` | Supervisor | Supervisor approves a claim (required for sensitive documents). |
| POST | `/cases/:id/claims/reject` | Supervisor | Reject a fraudulent claim. |
| GET | `/public/cases/search` | Public | Search by `document_number` or `reference_code`. Returns masked results. |
| POST | `/public/cases/:id/claim` | Public | Submit a claim for a found item. |
| POST | `/public/otp/request` | Public | Request OTP via Twilio Verify. |
| POST | `/public/otp/verify` | Public | Verify OTP code entered by user. |
| GET | `/reports/cases` | Supervisor | Cases grouped by district, sector, item type, status. |
| GET | `/reports/inventory` | Supervisor | Inventory reconciliation — `IN` vs `OUT` per item type. |
| GET | `/reports/resolution-time` | Supervisor | Average time from case creation to resolution. |
| GET | `/admin/users` | Admin | List staff users. |
| POST | `/admin/users` | Admin | Create new staff/supervisor account. |
| PATCH | `/admin/users/:id` | Admin | Update user details or role. |
| DELETE | `/admin/users/:id` | Admin | Soft-delete (deactivate) user account. |
| POST | `/webhooks/twilio/status` | Twilio only | Twilio status callback to update notification `DELIVERED/FAILED` in DB. |

---

## 9. NODE.JS EXPRESS SERVER — FOLDER STRUCTURE

```text
lost-found-server/
├── .env                        ← All secrets and config
├── .env.example                ← Template for new developers
├── package.json
├── server.js                   ← Entry point — starts Express
├── knexfile.js                 ← DB config (SQLite / MySQL switch)
│
├── config/
│   ├── database.js             ← Knex instance (reads DB_TYPE from .env)
│   ├── twilio.js               ← Twilio client setup
│   └── mailer.js               ← Nodemailer transporter
│
├── migrations/                 ← Knex migration files (run once to create tables)
│   ├── 001_create_users.js
│   ├── 002_create_people_registry.js
│   ├── 003_create_found_cases.js
│   ├── 004_create_claims.js
│   ├── 005_create_notifications.js
│   ├── 006_create_audit_log.js
│   └── 007_create_inventory_ledger.js
│
├── seeds/                      ← Sample data for development
│   ├── seed_users.js
│   └── seed_registry.js
│
├── middleware/
│   ├── auth.js                 ← JWT verify + attach user to req
│   ├── role.js                 ← requireRole('STAFF'), requireRole('SUPERVISOR')
│   ├── auditLogger.js          ← Auto-logs every mutating request
│   └── upload.js               ← Multer config for /uploads folder
│
├── routes/
│   ├── auth.routes.js
│   ├── cases.routes.js
│   ├── registry.routes.js
│   ├── claims.routes.js
│   ├── public.routes.js
│   ├── reports.routes.js
│   ├── admin.routes.js
│   └── webhooks.routes.js
│
├── controllers/
│   ├── auth.controller.js
│   ├── cases.controller.js
│   ├── registry.controller.js
│   ├── claims.controller.js
│   ├── public.controller.js
│   ├── reports.controller.js
│   └── admin.controller.js
│
├── services/
│   ├── matchingService.js      ← People Registry lookup logic
│   ├── notificationService.js  ← Orchestrates Voice + SMS + Email
│   ├── twilioService.js        ← Twilio Voice + Verify calls
│   ├── mailerService.js        ← Nodemailer email sending
│   ├── inventoryService.js     ← IN/OUT ledger writes
│   ├── auditService.js         ← Audit log writes
│   └── otpService.js           ← OTP request + verify
│
├── uploads/                    ← Uploaded item photos (served as static)
└── utils/
    ├── referenceCode.js        ← Generates RWF-YYYY-NNNNN codes
    ├── maskDocument.js         ← Masks doc number: RW****1234
    └── validators.js           ← Input validation helpers
```

### 9.1 Environment Variables (`.env`)

```env
# Server
PORT=3000
NODE_ENV=development

# Database — switch between sqlite and mysql
DB_TYPE=sqlite                  # Change to: mysql
SQLITE_PATH=./data/lostfound.db

# MySQL (used when DB_TYPE=mysql)
DB_HOST=localhost
DB_PORT=3306
DB_NAME=lostfound
DB_USER=root
DB_PASSWORD=your_password

# JWT
JWT_SECRET=your_super_secret_key
JWT_EXPIRES_IN=8h

# Twilio
TWILIO_ACCOUNT_SID=ACxxxxxxxxx
TWILIO_AUTH_TOKEN=xxxxxxxxx
TWILIO_PHONE_NUMBER=+1234567890
TWILIO_VERIFY_SERVICE_SID=VAxxxxxxxxx

# Nodemailer (SMTP)
SMTP_HOST=smtp.gmail.com
SMTP_PORT=587
SMTP_USER=your@gmail.com
SMTP_PASS=your_app_password
EMAIL_FROM=Rwanda Lost & Found <noreply@lostfound.rw>

# File Storage
UPLOADS_DIR=./uploads
MAX_FILE_SIZE_MB=5

# Cloudflare (CDN for uploads)
CLOUDFLARE_ZONE_ID=optional_for_cache_purge
```

### 9.2 SQLite ↔ MySQL Switch (Knex)

The `knexfile.js` reads `DB_TYPE` from `.env` and selects the correct Knex client. All SQL is written using Knex query builder — no raw SQL — which ensures both databases work without code changes.

The developer runs `npm run migrate` once and all 7 tables are created in whichever DB is configured. To switch from SQLite to MySQL, the developer changes one line in `.env` (`DB_TYPE=mysql`) and provides MySQL credentials. No other code changes.

---

## 10. FLUTTER — APP STRUCTURE & SCREENS

### 10.1 Project Layout (Shared Codebase)

One Flutter project targets all three surfaces. Conditional rendering distinguishes staff, admin/supervisor, and public views. Feature flags or route guards based on JWT role determine what each user sees.

```text
lost_found_flutter/
├── lib/
│   ├── main.dart               ← Entry point, router setup
│   ├── core/
│   │   ├── api/                ← HTTP client (Dio), interceptors, base URLs
│   │   ├── auth/               ← JWT storage (flutter_secure_storage), auth state
│   │   ├── constants/          ← Colors, routes, strings, enums
│   │   ├── models/             ← Dart model classes (Case, Registry, Claim...)
│   │   └── utils/              ← Formatters, validators, helpers
│   │
│   ├── features/
│   │   ├── auth/               ← Login screen, auth provider
│   │   ├── cases/              ← Case list, create case, case detail
│   │   ├── registry/           ← Registry search, add entry, bulk import
│   │   ├── claims/             ← Claim review, approve/reject (supervisor)
│   │   ├── notifications/      ← Notification log view
│   │   ├── inventory/          ← IN/OUT ledger view, reconciliation
│   │   ├── reports/            ← Charts and summary reports
│   │   ├── admin/              ← User management
│   │   └── public/             ← Public search portal + claim submission
│   │
│   └── shared/
│       ├── widgets/            ← Reusable UI components
│       └── theme/              ← AppTheme, colors, text styles
│
├── android/
├── ios/
└── web/
```

### 10.2 Color Theme

Light theme only. Consistent palette across all three surfaces.

| Role | Hex Value | Usage |
|---|---|---|
| Primary | `#1A6B8A` | App bar, primary buttons, headings, key UI elements |
| Secondary / Teal | `#27A69A` | Dividers, section banners, secondary buttons, success states |
| Accent / Amber | `#F5A623` | Warning badges, status highlights (`NOTIFIED`), action prompts |
| Background | `#F5F9FB` | Main scaffold background — light blue-grey |
| Surface / Cards | `#FFFFFF` | Card backgrounds, dialogs, input fields |
| Light Blue Fill | `#E8F4F8` | Table header alternates, info banners |
| Text Primary | `#1C2B36` | Body text, labels, input values |
| Text Secondary | `#4A7A8A` | Subtitles, hints, secondary labels |
| Error / Danger | `#D32F2F` | Error states, rejected claims, failed notifications |
| Success | `#388E3C` | `RESOLVED` status badge, verified states |

### 10.3 All Required Screens

**Staff Mobile App:**

- Login Screen — email + password, JWT stored in `flutter_secure_storage`.
- Dashboard / Home — summary cards: today's new cases, unmatched items, pending claims.
- Case List Screen — filterable by district, sector, status, `item_type`. Pull to refresh.
- Create Case Screen — form with: category selector, item type, document number (for sensitive), title, description, district/sector dropdowns, pickup point, found date, photo upload.
- Case Detail Screen — full case info, matched person details (masked doc number), status badge, action buttons (Notify, Verify, Resolve, Escalate).
- Notification Log Screen — shows Voice/SMS/Email history for the case.
- Registry Search Screen — search People Registry by document number. Displays match.
- Add to Registry Screen — form to add a new person on-the-spot.
- Inventory Ledger Screen — IN/OUT entries for a case or all sensitive docs.
- Profile / Settings Screen — staff name, district, change password.

**Web Admin/Supervisor Panel (Flutter Web):**

- Dashboard — system-wide stats: every case status count, cases by district, resolution rates, and items in storage.
- All Cases View — full case table with advanced filters and export.
- Pending Claims Review — list of `CLAIM_SUBMITTED` cases needing supervisor approval.
- Claim Detail — side-by-side: claimant answers vs staff-recorded description. Approve / Reject buttons.
- Inventory Reconciliation — IN vs OUT table per item type. Highlights discrepancies.
- Reports Screen — bar charts (cases by district), pie chart (item types), line chart (monthly trends).
- Resolution Time Analytics — average days from creation to resolution.
- User Management — list staff, add staff, edit role/district, deactivate.
- Registry Management — view, search, edit, bulk import (CSV upload).
- Audit Log Viewer — searchable log of all actions with user, timestamp, case ref.

**Public Portal (Flutter Web — Citizens):**

- Landing / Search Page — clean search bar: enter document number or reference code.
- Search Results Page — shows masked result (e.g. “National ID ending in ****5678 found in Kigali, Gasabo. Reference: RWF-2024-00123”).
- Claim Submission Form — name, phone, OTP verification. For general items: ownership verification questions (describe color, contents, brand, etc.).
- OTP Entry Screen — 6-digit code input with resend option.
- Claim Status Page — shows current status of submitted claim.
- Pickup Instructions Page — shown after verification is complete.

---

## 11. FILE STORAGE — LOCAL + CLOUDFLARE CDN

Item photos and document images are stored in a dedicated `/uploads` folder on the Node.js server. This keeps the setup simple and avoids third-party storage costs.

**How it works:**

1. Staff uploads a photo via the Flutter app → multipart `POST` to `/cases/:id/photo`.
2. Multer middleware on the server saves the file to `/uploads/{year}/{month}/{uuid}.jpg`.
3. The file path is stored in the `found_cases.photo_path` column.
4. Express serves `/uploads` as a static folder at `https://yourserver.com/uploads/`.
5. Cloudflare sits in front — it caches all `/uploads/*` files at the edge globally.
6. Flutter app requests photo URLs → Cloudflare serves from cache on repeat visits.

**Security Considerations:**

- Sensitive document images (passport photos etc.) use UUID filenames — not guessable.
- File type validation: only `jpg`, `jpeg`, `png`, `webp` allowed. Max size from `.env` (default 5MB).
- Original filenames are never used — replaced with UUID to prevent injection.
- Option: Set Cloudflare access rules to only cache `/uploads/public/*` and protect `/uploads/sensitive/*` behind server-side auth checks.

---

## 12. SECURITY IMPLEMENTATION

| Security Measure | Implementation |
|---|---|
| JWT Authentication | Every protected endpoint requires a valid JWT in the `Authorization` header. Token includes user id, role, district. Expires in 8 hours. |
| Role-Based Access | `requireRole()` middleware on every route. Staff cannot access supervisor routes. Public routes have no auth but are rate-limited. |
| Document Masking | Public search results never show full document numbers. Always masked (e.g. `RW****5678`). Full number visible only to Staff/Supervisor. |
| Password Hashing | `bcryptjs` with salt rounds = 12. Passwords never stored plain. Staff accounts created by Admin only. |
| OTP Expiry | Twilio Verify OTPs expire in 10 minutes. After 3 failed attempts the claim is locked. |
| Rate Limiting | `express-rate-limit` on all public endpoints. OTP request endpoint: max 3 per phone per 10 minutes. |
| Helmet.js | Security headers (HSTS, XSS Protection, Content Security Policy) on all responses. |
| Audit Trail | Every state change, release, login, and registry update is written to `audit_log`. Rows are INSERT-only — no updates or deletes allowed. |
| Supervisor Approval | Passports, Driving Licences, and Bank Cards require a supervisor JWT to approve the claim before staff can resolve. |
| HTTPS Only | All communication is TLS. In production: Nginx reverse proxy with Let's Encrypt certificate in front of Node.js. |
| CORS | CORS configured to allow only Flutter Web app origins. Mobile apps communicate directly (not browser-constrained). |

---

## 13. DEVELOPMENT PHASES

| Phase | Focus | Deliverables |
|---|---|---|
| Phase 1 — MVP | Core Workflow | Server setup + DB migrations (SQLite). User auth (JWT). Create case, registry matching. Case status transitions. Twilio OTP only. Basic Flutter Staff mobile app. Public search + claim portal. |
| Phase 2 — Notifications | Twilio Voice + Email | Twilio Voice call on match. Nodemailer email for sensitive docs. Notification log in app. Twilio webhook callbacks. SMS fallback on voice failure. |
| Phase 3 — Admin & Inventory | Admin/Supervisor Tools | Flutter Web Admin/Supervisor Panel. Supervisor claim approval flow. Inventory Ledger UI. Audit Log Viewer. People Registry management + CSV bulk import. |
| Phase 4 — Reports | Analytics | Reports screen with charts. Resolution time analytics. Inventory reconciliation report. MySQL option tested and documented. |
| Phase 5 — Polish | Production Hardening | Nginx + HTTPS setup. Cloudflare CDN configuration. Multilingual support (Kinyarwanda, French, English). Load testing. Security audit. Deployment documentation. |

---

## 14. DETAILED WORKFLOW — BOTH ITEM TYPES

### 14.1 Sensitive Documents (National ID, Passport, Driving Licence, Bank Card, Student Card)

1. Staff opens Flutter mobile app → Create Case → selects category: `SENSITIVE_DOCUMENT`, `item_type` (e.g. `PASSPORT`).
2. Staff enters `document_number` found on the item, title, description, district, sector, `pickup_point_name`, `found_date`. Optionally uploads a photo.
3. On save → `POST /cases` → server performs People Registry lookup on `document_number + document_type`.
4. If match found: case status = `MATCHED`. `matched_person_id` linked. Audit log: `CASE_CREATED + REGISTRY_MATCH`.
5. Server auto-triggers `notificationService`: Twilio Voice call → Twilio SMS → Nodemailer email (if email exists). Status → `NOTIFIED`.
6. Inventory Ledger: `IN` entry written automatically on case creation.
7. Owner sees missed call + SMS → visits public portal → enters document number or reference code.
8. Search result shows masked info → owner submits claim → `POST /public/cases/:id/claim`.
9. Server calls Twilio Verify → sends OTP to `claimer_phone`. Status → `CLAIM_SUBMITTED`.
10. Owner enters OTP → `POST /public/otp/verify` → if correct: `otp_verified = true`. Status → `VERIFIED`.
11. For sensitive docs: supervisor receives notification in admin panel → reviews claim → approves or rejects → status → `READY_FOR_PICKUP` or `ESCALATED`.
12. Owner visits office. Staff performs second OTP verification at counter → `POST /cases/:id/verify`.
13. Staff hands over item → `POST /cases/:id/resolve`. Status → `RESOLVED`. Inventory Ledger: `OUT` entry. Audit log: `CASE_RESOLVED` with `resolved_by + timestamp`.

### 14.2 General Items (Wallet, Bag, Glasses, Keys, Phone, Other)

1. Staff creates case with category: `GENERAL_ITEM`. No `document_number`. Focus on detailed title, description (color, brand, contents, unique marks), photo upload.
2. Status starts as `UNMATCHED` (no registry lookup possible).
3. No auto-notification (no phone to call). Case is publicly searchable.
4. Owner searches public portal using reference code or keyword description.
5. Owner submits claim → answers ownership verification questions (describe contents, brand, color).
6. Staff reviews claim — compares `proof_answers` to the description they recorded. If confident: approves claim manually. Status → `VERIFIED` → `READY_FOR_PICKUP`.
7. General items do **not** require supervisor approval (unless escalated). No second OTP round needed (single OTP on claim submission is sufficient).
8. Owner collects item → staff resolves case. Audit trail recorded.

---

## 15. DEPLOYMENT ARCHITECTURE

| Component | Deployment Notes |
|---|---|
| Node.js Server | VPS (DigitalOcean, Hetzner, or local server in Rwanda). PM2 for process management and auto-restart. Start command: `pm2 start server.js --name lostfound`. |
| Nginx | Reverse proxy in front of Node.js on port 80/443. Terminates HTTPS (Let's Encrypt). Forwards to `localhost:3000`. Also serves `/uploads` as static files. |
| SQLite (default) | File stored at `/var/data/lostfound.db` on the VPS. No installation required. Suitable for single-server deployments. |
| MySQL (optional) | Install MySQL on same server or use managed DB service. Update `.env`: `DB_TYPE=mysql` + credentials. Run migrations. |
| Flutter Web (Admin + Public) | `flutter build web` → outputs to `/build/web`. Deploy to Nginx as static files OR serve from same Nginx under `/admin` and `/portal` paths. |
| Flutter Mobile | `flutter build apk` → distribute APK to staff directly (side-load or MDM). iOS: requires Apple Developer account. |
| Cloudflare | Point domain DNS to server IP via Cloudflare. Enable proxy (orange cloud). CDN auto-caches `/uploads/*` files. Free tier sufficient. |
| Backups | Daily cron job copies SQLite DB file and `/uploads` folder to a backup location. For MySQL: `mysqldump` cron. |

---

## 16. PEOPLE REGISTRY — DETAILED DESIGN

The People Registry is the heart of the automated matching system. It is deliberately flexible to support Rwanda's evolving landscape of official identification.

**What It Stores:**

- National ID numbers (16-digit Rwandan NID format).
- Passport numbers (citizens or foreign nationals registered in the system).
- Driving licence numbers.
- Student card numbers (for institutions that provide data).
- Bank card numbers (if banking institutions share partial data or owners self-register).

**Two Registration Paths:**

**Path A — Bulk Import:**

- Admin uploads a CSV file via the Admin Panel → `POST /admin/registry/import`.
- Server validates each row (required: `document_number`, `document_type`, `full_name`, `phone`).
- Duplicate `document_number + document_type` combinations are skipped (not overwritten).
- Import result shows: X records added, Y duplicates skipped, Z errors.
- `source = "BULK_IMPORT"` on all rows created this way.

**Path B — On-the-Spot Staff Registration:**

- Owner arrives at office. Staff searches registry by `document_number` → not found.
- Staff opens Add to Registry form (mobile app or admin panel) → fills `document_number`, `document_type`, `full_name`, `phone`, optional `email`.
- `POST /admin/registry` → record created with `source = "MANUAL"`, `registered_by = staff_id`.
- From this point, this person's documents will auto-match in future lost cases.

**Matching Logic in the Server (`matchingService.js`):**

1. Incoming found case has `document_number` and `item_type` (used to infer `document_type`).
2. Server queries: `SELECT * FROM people_registry WHERE document_number = ? AND document_type = ?`
3. If 1 row found → match confirmed. Set `found_cases.matched_person_id = registry.id`.
4. If 0 rows → status remains `UNMATCHED`. Staff can manually search registry and link.
5. If staff finds owner physically at the office → add to registry → manually link the case.

---

## 17. REPORTING & ANALYTICS

All reports are generated server-side by SQL aggregation queries and returned as JSON. Flutter renders them as charts using the `fl_chart` or `syncfusion_flutter_charts` package.

- Cases by District Report — bar chart showing number of cases per Rwandan district. Filterable by date range.
- Cases by Sector Report — drill-down from district to sector level.
- Cases by Item Type — pie chart: National ID vs Passport vs Wallet vs Phone etc.
- Cases by Status — how many are `UNMATCHED`, `MATCHED`, `NOTIFIED`, `RESOLVED` etc. at any given time.
- Resolution Time Analytics — average number of days from case creation to `RESOLVED` status, broken down by item type and district.
- Inventory Reconciliation — table showing: item type | total `IN` | total `OUT` | currently in storage. Highlights negative discrepancies (`OUT > IN = data error`).
- Notification Success Rate — what % of voice calls were `DELIVERED` vs `FAILED`. Helps identify Twilio issues or invalid phone numbers.
- Staff Performance — number of cases created and resolved per staff member per period.

---

## 18. KEY PACKAGES & DEPENDENCIES

### 18.1 Node.js Backend

| Package | Purpose |
|---|---|
| express | HTTP server framework |
| knex | SQL query builder + migrations. Works with both SQLite and MySQL drivers |
| better-sqlite3 | SQLite driver for Knex (default DB) |
| mysql2 | MySQL driver for Knex (switched via `.env`) |
| jsonwebtoken | JWT sign and verify |
| bcryptjs | Password hashing |
| twilio | Official Twilio SDK for Voice calls and Verify (OTP) |
| nodemailer | Email sending via SMTP |
| multer | Multipart file upload middleware for item photos |
| helmet | Security HTTP headers |
| cors | Cross-Origin Resource Sharing configuration |
| express-rate-limit | Rate limiting for public endpoints and OTP requests |
| uuid | Generate UUID filenames for uploaded photos |
| csv-parser | Parse CSV files for bulk People Registry import |
| dotenv | Load `.env` variables into `process.env` |
| morgan | HTTP request logging for development |

### 18.2 Flutter (Dart)

| Package | Purpose |
|---|---|
| dio | HTTP client for API calls. Supports interceptors for JWT injection |
| flutter_secure_storage | Securely store JWT token on device |
| provider or riverpod | State management for auth state, case list, form state |
| go_router | Declarative routing. Role-based route guards |
| image_picker | Photo selection from camera or gallery for item upload |
| cached_network_image | Display and cache item photos loaded from server/CDN |
| fl_chart | Charts for the reports dashboard (bar, pie, line) |
| intl | Date/time formatting, number formatting, localization |
| pinput | OTP input field widget (6-digit PIN entry) |
| dropdown_search | Searchable dropdown for district/sector selection |
| file_picker | CSV file selection for bulk registry import (admin only) |
| flutter_dotenv | Load different API base URLs per environment (dev / prod) |

---

## 19. SUMMARY — EVERYTHING AT A GLANCE

| What | How |
|---|---|
| Apps | 3 Flutter surfaces: Staff Mobile, Web Admin/Supervisor Panel, Public Portal |
| Backend | Node.js Express server — mandatory. All logic, auth, Twilio, email, files |
| Database | SQLite by default. Switch to MySQL by changing 1 env variable |
| Registry Matching | Auto-query on case creation. Match by `document_number + document_type` |
| Registry Population | CSV bulk import OR on-the-spot manual staff entry |
| Voice Notification | Twilio Programmable Voice → TTS call to owner on `MATCHED` |
| SMS Notification | Twilio SMS alongside voice / fallback on voice failure |
| Email Notification | Nodemailer SMTP for sensitive docs when email is in registry |
| OTP Verification | Twilio Verify — on claim submission and at sensitive document release |
| File Storage | Local `/uploads` folder on server. Cloudflare CDN caches delivery |
| Inventory Tracking | `IN` entry on case creation, `OUT` entry on resolution. Ledger reconciliation report |
| Audit Trail | INSERT-only `audit_log` table. Every action logged with user, timestamp, case |
| Supervisor Approval | Required before releasing Passport, Driving Licence, Bank Card |
| Security | JWT roles, bcrypt passwords, document masking, rate limiting, Helmet, HTTPS |
| Reporting | 8 report types: by district, sector, item type, status, resolution time, inventory |
| Deployment | VPS + Nginx + PM2. Flutter Web as static files. Mobile APK side-loaded |
| Theme | Light only. Primary: `#1A6B8A` teal-blue. Accent: `#F5A623` amber |

---

*End of Implementation Plan — Rwanda Lost & Found System v1.0*
