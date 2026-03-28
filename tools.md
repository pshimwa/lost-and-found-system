# Lost & Found System Tools Guide

This document is based on `project.md`, `project_structure.md`, and the current source code inside `app/` and `server/`.

It is meant to help a reader quickly understand:

- what the application does
- which tools and technologies are used
- what runs on the frontend and what runs on the server
- which security measures are in place
- which database and external services are involved
- where to look in the project to understand each feature

## 1. What This App Does

The Rwanda Lost & Found System helps staff record found items, match sensitive documents to owners, notify people, verify claims, and track resolution.

The project currently has three main user-facing surfaces:

- Public portal: citizens search for lost/found items and submit claims
- Staff portal: staff create cases, manage found items, search the registry, and resolve cases
- Admin/Supervisor portal: supervisors and admins review claims, manage users, view reports, audit logs, archived items, and deleted backups

The backend is responsible for authentication, matching, notifications, OTP handling, audit logging, file uploads, and database access.

## 2. Architecture Summary

### Frontend

- Built with Flutter in `app/`
- One Flutter project serves web and desktop/mobile targets
- Main entry point: `app/lib/main.dart`
- Routing is handled with `go_router`
- State is handled with `provider`
- API calls are made with `dio`

### Backend

- Built with Node.js + Express in `server/`
- Main runtime entry point: `server/server.js`
- Routes are split into focused route files in `server/routes/`
- Controllers live in `server/controllers/`
- Reusable business logic lives in `server/services/`
- Security and upload middleware live in `server/middleware/`

### Database

- SQLite is the active default database
- Database access is done through Knex
- Migrations define the schema in `server/migrations/`
- Default database file: `server/data/lostfound.db`

## 3. Programming Languages And What They Are Used For

| Language | Where Used | Purpose |
|---|---|---|
| Dart | `app/` | Builds the public portal, staff portal, and admin portal UI |
| JavaScript | `server/` | Runs the API server, business logic, security middleware, and integrations |
| SQL via Knex migrations | `server/migrations/` | Defines and evolves database tables |
| JSON | `locations.json`, API payloads | Stores config-style data and request/response bodies |
| HTML/TwiML | notification/email generation | Email markup and Twilio voice call speech payloads |

## 4. Frontend Tools And Libraries

These are the main frontend tools currently used in the repo.

| Tool / Library | Used For |
|---|---|
| Flutter | Cross-platform UI for public, staff, and admin experiences |
| Material UI widgets | Forms, tables, dialogs, navigation, cards, and layout |
| `go_router` | Routing between `/public`, `/login`, `/staff`, and `/admin` |
| `provider` | App state, especially authentication state |
| `dio` | HTTP client for calling the backend API |
| `intl` | Date and text formatting |
| `image_picker` | Selecting images for case photos |
| `file_picker` | Selecting CSV files and uploaded assets |
| `printing` + `pdf` | Printable/exportable documents and reports |
| `window_manager` | Window sizing and constraints for desktop-style usage |

### Main frontend files to know

- `app/lib/main.dart`: app bootstrap, providers, route guards
- `app/lib/core/network/api_service.dart`: API base URL and auth header injection
- `app/lib/core/auth/auth_controller.dart`: login, logout, current user, role-based home route
- `app/lib/features/public/public_portal.dart`: public search and claim experience
- `app/lib/features/staff/staff_portal.dart`: staff workflows and pages
- `app/lib/features/admin/admin_portal.dart`: admin and supervisor workflows
- `app/lib/shared/widgets/`: reusable table, shell, status, and hover widgets

## 5. Backend Tools And Libraries

These are the main server-side tools currently used in the repo.

| Tool / Library | Used For |
|---|---|
| Node.js | Runs the backend |
| Express | API routing and request handling |
| Knex | Database queries and migrations |
| `sqlite3` | Active database driver in the current repo |
| `jsonwebtoken` | JWT access and refresh token handling |
| `bcryptjs` | Password hashing |
| `helmet` | Security HTTP headers |
| `cors` | Controlled cross-origin access |
| `express-rate-limit` | Throttling public and OTP endpoints |
| `multer` | Multipart file uploads |
| `sharp` | Public-safe blurred image generation |
| `uuid` | Safe random filenames for uploads |
| `csv-parser` | Registry CSV import |
| `nodemailer` | Email notifications through SMTP |
| `twilio` | SMS, voice call, and OTP integration |
| `dotenv` | Loads environment variables |
| `morgan` | HTTP request logging in development |
| `nodemon` | Development auto-restart |

### Main backend files to know

- `server/server.js`: Express server startup, middleware, route mounting, health check
- `server/routes/`: route-level API structure
- `server/controllers/`: request handling logic
- `server/services/`: matching, notification, OTP, mail, audit, inventory, and session logic
- `server/config/database.js`: database connection setup
- `server/knexfile.js`: SQLite and planned MySQL config
- `server/middleware/auth.js`: JWT verification
- `server/middleware/role.js`: role-based authorization
- `server/middleware/upload.js`: upload validation and storage rules

## 6. Database Explanation

The project uses an internal database instead of a real government identity API.

### Main database role

The database is the system's source of truth for:

- users and roles
- people registry entries
- found item cases
- lost item reports
- claims
- notifications
- inventory movement
- audit logs
- deleted backup records

### Important tables in this project

- `users`: staff, supervisors, admins
- `people_registry`: internal identity/reference records used for matching documents
- `found_cases`: found item workflows
- `lost_cases`: lost item reports that can be matched against found items
- `claims`: public claims submitted against found cases
- `notifications`: SMS, email, and voice delivery history
- `audit_log`: accountability trail for important actions
- `inventory_ledger`: IN/OUT movement tracking for stored items
- `admin_password_resets`: admin reset verification flow

### Database tool choice

- Current working database: SQLite
- Query/migration layer: Knex
- Default database file: `server/data/lostfound.db`

### Important implementation note

`server/knexfile.js` includes both SQLite and MySQL configuration, but the current `server/package.json` only installs `sqlite3`. That means SQLite is the real working database in this repo today, while MySQL is planned/configurable architecture rather than fully wired runtime support.

## 7. External APIs And Services

### 7.1 People Registry

There is no official Rwanda government API in this project.

Instead, the app uses an internal `people_registry` table as a substitute lookup service. This is one of the most important concepts in the system:

- staff records a found sensitive document
- the server checks `people_registry`
- if a match exists, the owner can be notified

So the People Registry acts like a simulated national reference service.

### 7.2 Twilio

Twilio is the main external communications integration.

It is used for:

- SMS notifications
- voice call notifications
- OTP delivery and verification

Important implementation detail:

- the repo supports mock mode when real Twilio credentials are not enabled
- real sending depends on environment variables and `REAL_NOTIFY=true`

### 7.3 Email via SMTP / Nodemailer

Email notifications are sent through SMTP using Nodemailer.

Used for:

- notifying matched owners
- sending item/resolution updates
- supporting sensitive-document communication flows

Important implementation detail:

- if SMTP is not configured, the mail service returns a mock success instead of failing hard

### 7.4 File Storage

Uploaded images are stored locally on the server in `server/uploads/`.

The server also creates blurred public-safe images for the public portal using `sharp`, so the public side does not always expose original sensitive photos directly.

### 7.5 Cloudflare

`project_structure.md` describes Cloudflare CDN caching for uploads as part of the intended deployment architecture. That is a deployment/infrastructure plan, not a direct code dependency inside this repo.

## 8. Security Measures Used In This Project

Security is handled mainly on the server side.

### Authentication and authorization

- JWT access tokens are verified in `server/middleware/auth.js`
- role checks are enforced in `server/middleware/role.js`
- refresh token IDs and revoked access token JTIs are tracked in `server/services/sessionService.js`
- admin, supervisor, and staff access are separated by route-level guards

### Password security

- passwords are hashed with `bcryptjs`
- hashing uses salt rounds before values are stored in the database

### OTP protection

- OTP codes expire after 10 minutes
- OTP verification locks after 3 failed attempts in the in-memory OTP service
- public OTP endpoints are rate-limited

### API and transport security

- `helmet` adds common HTTP security headers
- `cors` restricts allowed origins
- public endpoints use rate limiting
- the architecture documents expect HTTPS in deployment

### Sensitive data protection

- public document numbers are masked
- public photo access uses blurred copies for safer display
- uploaded filenames are replaced with UUIDs instead of keeping user filenames

### File upload protection

- only JPG, PNG, and WEBP are accepted
- upload size is limited
- uploads are stored into controlled folders by year/month

### Accountability and auditability

- actions are written into `audit_log`
- supervisors/admins can inspect case audit history
- the system also includes archive, freeze, soft-delete, and deleted-backup management features

## 9. Frontend Navigation Guide

The frontend is organized by portal, not by many separate route files. Each major portal contains many internal pages and dialogs.

### Public portal

File: `app/lib/features/public/public_portal.dart`

Main experience:

- search recent or known cases
- filter by district, sector, item type, and status
- open case details
- submit a claim
- request and verify OTP
- view pickup or review outcome

This is the main place to understand the citizen journey.

### Staff portal

File: `app/lib/features/staff/staff_portal.dart`

Main sections visible in the current UI:

- Dashboard
- Case List
- Create Case
- Registry Search
- Add Registry
- Inventory
- Reporters
- Owners
- Profile

This is the best file to read for operational workflows.

### Admin/Supervisor portal

File: `app/lib/features/admin/admin_portal.dart`

Main sections visible in the current UI:

- Dashboard
- All Cases
- Archived
- Deleted Backups
- Claims Review
- Reports
- Inventory
- Users
- Registry
- Audit Logs

This is the best file to read for management, analytics, moderation, and recovery features.

## 10. Backend Navigation Guide

If someone wants to understand the server quickly, this is the best reading order.

### Step 1: Start at server startup

- `server/server.js`

This shows:

- middleware setup
- CORS rules
- Helmet setup
- route mounting
- uploads static hosting
- background services startup

### Step 2: Read the route files

- `server/routes/auth.routes.js`
- `server/routes/cases.routes.js`
- `server/routes/lostCases.routes.js`
- `server/routes/public.routes.js`
- `server/routes/claims.routes.js`
- `server/routes/registry.routes.js`
- `server/routes/reports.routes.js`
- `server/routes/admin.routes.js`
- `server/routes/webhooks.routes.js`

These show the API surface of the app.

### Step 3: Read services for business logic

- `server/services/matchingService.js`: registry matching
- `server/services/matchingQueueService.js`: automated/background matching
- `server/services/notificationService.js`: SMS, email, voice notifications
- `server/services/otpService.js`: OTP generation and validation
- `server/services/mailerService.js`: SMTP email sending
- `server/services/twilioService.js`: Twilio wrapper with mock/real modes
- `server/services/inventoryService.js`: stock-style tracking
- `server/services/auditService.js`: audit writing

### Step 4: Read migrations for data design

- `server/migrations/`

This is the clearest place to understand the real schema evolution in this repository.

## 11. Important Project Notes For Reviewers

These notes help distinguish current implementation from architecture intent.

- SQLite is the active database in this repo today.
- MySQL is mentioned in architecture/config, but the runtime dependency is not currently installed.
- Twilio and email flows support mock mode, which is useful for development and demos.
- The frontend keeps auth state in memory through `AuthController`; there is no secure persistent token storage package currently present.
- `server/app.js` is not the main Express app. It is an SMTP test script.
- The codebase contains extra operational features beyond the original summary docs, including lost item reporting, case freeze/unfreeze, deleted backup restoration, and blurred public photos.

## 12. Short Overall Summary

This project uses Flutter on the frontend and Node.js/Express on the backend.

The frontend handles the public portal, staff portal, and admin/supervisor portal.

The backend handles:

- authentication
- authorization
- data storage
- matching logic
- notifications
- OTP verification
- uploads
- audits
- reporting

The most important external integration is Twilio, while the most important internal system concept is the People Registry database table that replaces a real government verification API.
