# UI PLAN & SCREEN GUIDE
## Rwanda Lost & Found System

**All Three Portals — Every Screen, Every Feature, Every Input Explained**

| Portal | Description |
|---|---|
| **Portal 1 — Staff App** | Flutter Mobile (Android/iOS). Field staff who physically find and record items, trigger notifications, verify identity at counter, and mark cases resolved. |
| **Portal 2 — Admin/Supervisor Panel** | Flutter Web (browser). Supervisors and admins who oversee operations, approve sensitive releases, manage users and registry, view analytics and audit trails. |
| **Portal 3 — Public Portal** | Flutter Web (browser). Citizens who lost items — they search, verify ownership, submit claims, and get pickup instructions without needing an account. |

---

# SECTION 1 — THE THREE PORTALS: KEY DIFFERENCES

Understanding why these portals are separate, who uses each one, and what access they have is critical before diving into individual screens. The split is deliberate — it keeps sensitive information away from the public, and it keeps administrative power away from field staff.

| Dimension | Staff App | Admin/Supervisor Panel | Public Portal |
|---|---|---|---|
| **Platform** | Flutter Mobile App | Flutter Web (browser) | Flutter Web (browser) |
| **Users** | Field staff with accounts | Supervisors + Admins with accounts | Any citizen — no account needed |
| **Auth** | JWT login required | JWT login required (higher role) | No login. OTP only for claims |
| **Can Create Cases** | ✔ Yes | ✔ Yes (rarely — admin level) | ✘ No |
| **Can See Full Doc Number** | ✔ Yes (for their district) | ✔ Yes (all districts) | ✘ No — always masked |
| **Can Approve Claims** | ✘ No | ✔ Yes (sensitive docs only) | ✘ No |
| **Can Manage Users** | ✘ No | ✔ Admin only | ✘ No |
| **Can View Reports** | Limited (own district) | ✔ Full system-wide | ✘ No |
| **Can Edit Registry** | ✔ Add on-the-spot only | ✔ Full CRUD + bulk import | ✘ No |
| **Navigation Style** | Bottom nav bar (mobile) | Left sidebar (web) | Top nav (web, minimal) |
| **Primary Color** | #1E8C75 — Teal-green | #1A6B8A — Deep blue | #D4870A — Amber |

---

# SECTION 2 — STAFF MOBILE APP (Flutter Mobile)

The Staff App is a mobile-first Flutter application used by field officers. They are the first point of contact with found items. Everything they do feeds into the central system. The app must be fast, offline-tolerant where possible, and focused on task completion — not dashboards or reports.

## 2.1 — Navigation Structure

The Staff App uses a bottom navigation bar with 5 tabs. This is standard mobile UX — thumb-reachable, always visible, no hidden menus.

| Tab | Icon | What it contains |
|---|---|---|
| **Home** | 🏠 Dashboard icon | Summary stats, quick actions, today's activity. |
| **Cases** | 📋 List icon | All cases — filterable list view. Tap to open detail. |
| **New Case** | ➕ Plus (FAB button) | Shortcut to case creation form. Centre position = most used. |
| **Registry** | 👤 Person icon | Search People Registry. Add new person on-the-spot. |
| **Profile** | ⚙️ Settings icon | Staff profile, district info, change password, logout. |

## 2.2 — Login Screen

The only screen visible before authentication. Clean and minimal — staff are trained users, not first-time visitors.

- App logo + "Rwanda Lost & Found" title centered.
- Email input field — text keyboard, autofill enabled.
- Password input field — obscured by default with show/hide toggle icon.
- "Sign In" primary button — full width, teal-green color.
- Error banner (red) shown below button if credentials fail — shows specific message: "Invalid email or password."
- No "Forgot password" self-service — password resets done by Admin. Brief text: "Contact your supervisor to reset password."
- No "Register" link — accounts are created by Admin only.

*Why: Staff are pre-registered. Self-service registration would be a security risk for a system that handles sensitive government documents.*

## 2.3 — Dashboard / Home Screen

The first screen after login. Purpose: give staff an instant situational overview for their district. Everything here is scoped to the logged-in staff member's district automatically.

### Summary Cards Row (top — 2x2 grid)

- Card 1 — "Today's New Cases": count of cases created today in this district. Teal background.
- Card 2 — "Unmatched Items": cases with status UNMATCHED needing attention. Amber background (urgency signal).
- Card 3 — "Pending Claims": cases in CLAIM_SUBMITTED or VERIFIED status waiting for action. Blue background.
- Card 4 — "Resolved This Week": count of RESOLVED cases this week. Green background (positive metric).

*Why these 4: They represent the 4 things a staff member needs to prioritize each morning — what's new, what's stuck, what needs verification, and what's done.*

### Quick Actions Row (below cards)

- "Record Found Item" button — navigates to New Case form. Largest button, primary color.
- "Search Registry" button — navigates to Registry search. Secondary color.
- "Scan Reference Code" button — opens camera QR/barcode scanner to quickly pull up a case.

### Recent Activity Feed (below quick actions)

- List of the last 10 cases in this district — each item shows: reference code, item type icon, status badge (color-coded), time ago.
- Pull-to-refresh updates the feed.
- Tap any item → opens Case Detail screen.

*Why activity feed: Staff in the field need to quickly check if a case they created earlier got matched or notified without navigating through filters.*

### Notification Bell (top-right app bar)

- Badge count shows unread system alerts (e.g. "Case RWF-2024-00123 has been claimed by owner").
- Tapping opens a notifications list screen.

## 2.4 — Cases List Screen

The full list of cases in the staff member's district. This is the most-used screen after the dashboard.

### Filter Bar (sticky at top)

- Status filter — horizontal scrollable chip row: ALL | UNMATCHED | MATCHED | NOTIFIED | CLAIM_SUBMITTED | VERIFIED | RESOLVED. Active chip highlighted teal-green.
- Item Type filter — dropdown: All Types | National ID | Passport | Driving Licence | Bank Card | Wallet | Phone | Bag | Keys | Other.
- Date Range filter — date picker: Found From / Found To.
- Search bar — text input that filters by reference code, document number (partial), or description keyword. Live filtering as user types.
- "Clear Filters" link — resets all filters at once.

*Why: Cases can accumulate quickly. Staff need to isolate exactly what they're looking for — e.g., "show me all unmatched passports from this week."*

### Case List Items (each card shows)

- Reference code (bold) + item type icon on the left.
- Title/description preview (first 50 chars).
- District + Sector badges.
- Status badge — color-coded: UNMATCHED=grey, MATCHED=blue, NOTIFIED=amber, CLAIM_SUBMITTED=orange, VERIFIED=teal, RESOLVED=green.
- Found date — formatted as "3 days ago" or "15 Jan 2025."
- Tap the card → Case Detail screen.
- Long-press → quick action sheet: Notify, Resolve, Escalate (contextual based on status).

## 2.5 — Create Case Screen (New Case Form)

The most critical data-entry screen in the entire system. What staff enter here determines whether automatic matching works, whether the notification is accurate, and whether the item can be identified later. Every field matters.

### Step 1 — Item Category (mandatory first choice)

- Two large radio card buttons: "Sensitive Document" (ID card icon) and "General Item" (bag icon).
- Selection changes what fields appear below — this is conditional rendering.
- Choosing Sensitive Document reveals the `document_number` field. Choosing General Item hides it.

*Why: The document_number is what triggers People Registry matching. General items have no document number, so showing that field would confuse staff.*

### Step 2 — Item Type (mandatory)

- Dropdown with grouped options:  
  **SENSITIVE** (National ID, Passport, Driving Licence, Bank Card, Student Card) |  
  **GENERAL** (Wallet, Bag, Phone, Keys, Glasses, Other)
- Auto-selects category based on item type chosen (if user picks Passport, category snaps to Sensitive Document).

### Step 3 — Document Number (conditional — only for Sensitive Documents)

- Text input, uppercase auto-format for National IDs.
- Inline format hint below field: "e.g. 1 1990 8 0123456 7 8 9" for National ID.
- Real-time character counter for passport numbers.
- "Check Registry" button next to the field — staff can manually trigger a registry lookup before saving to confirm the match exists.
- If match found: green banner appears inline: "✔ Match found — John Doe, +250788123456."
- If no match: amber banner: "No match in registry. Case will be saved as UNMATCHED."

*Why the inline check button: Staff should know before saving whether the owner will be automatically notified. This prevents confusion about why a case stayed UNMATCHED.*

### Step 4 — Item Details

- Title field — short text input (max 100 chars). Placeholder: "e.g. Blue wallet with MTN card inside." Mandatory.
- Description field — multiline text area (min 3 lines, expands). For sensitive docs: describe physical condition, any damage. For general items: color, brand, unique marks, contents — this is CRITICAL for ownership verification. Mandatory.
- Character counter shows remaining characters for description.

*Why description is critical for general items: The description staff writes here becomes the answer key for ownership verification. If staff write "blue wallet" but don't mention the MTN card inside, they lose the best verification question.*

### Step 5 — Location

- District dropdown — searchable list of all 30 Rwanda districts. Mandatory.
- Sector dropdown — auto-populates based on selected district. Mandatory.
- Auto-fill button: "Use My District" — pre-fills with the staff member's registered district.
- Found Date — date picker, defaults to today, can be set to past dates. Mandatory.

### Step 6 — Pickup Point

- Pickup Point Name — text input. Placeholder: "e.g. Gasabo District Office, KG 5 Ave." Mandatory.
- Preset shortcuts: staff can tap from a list of common office locations pre-configured for their district.

### Step 7 — Photo Upload (optional)

- Upload button opens choice: "Take Photo" (camera) or "Choose from Gallery."
- Photo preview thumbnail shown after selection. Tap thumbnail to view full size. Tap X to remove.
- Max file size shown (5MB). Auto-compresses if over limit.
- For sensitive docs: staff are instructed NOT to photograph the full document number — only the physical item.

### Form Submission

- "Save Case" button — disabled until mandatory fields are complete. Button color shifts from grey to teal-green when form is valid.
- Loading spinner overlays the button while server request is in flight.
- On success: navigates to the newly created Case Detail screen with a green toast: "Case created and registry checked."
- On error: red banner shows specific server error (e.g. "Document number already has an open case").

## 2.6 — Case Detail Screen

The central hub for managing a single case. Every action on the case happens from here. The screen layout adapts based on current case status — buttons and sections that are not relevant to the current status are hidden.

### Header Section

- Reference code (large, bold) — e.g. RWF-2024-00123. Tap to copy to clipboard.
- Status badge — large, colored pill: color matches status type.
- Item type icon + item type label.
- Found date and district/sector.

### Item Information Card

- Title and full description text.
- Photo (if uploaded) — tappable thumbnail, opens full-screen viewer.
- Pickup point name.

### Matched Person Card (only visible if status ≥ MATCHED)

- Section header: "Owner Identified" with green check icon.
- Full Name (from People Registry).
- Phone number — tappable: offers "Call" or "Copy" action.
- Email address (if available) — tappable.
- Document number — shown partially masked: RW****5678. Full number visible only to Supervisor.

*Why masking even for staff: A staff member only needs to confirm it's a match, not read the full number. This reduces exposure of sensitive data.*

### Notification History Card

- List of all notifications sent: channel icon (phone/SMS/email), recipient, status (DELIVERED/FAILED), timestamp.
- "Resend Notification" button — re-triggers voice call + SMS. Only shown if status is MATCHED or NOTIFIED.

### Claims Section (visible when CLAIM_SUBMITTED or higher)

- Claimant name and phone.
- OTP verified badge (green tick or red X).
- Answers to ownership verification questions (`proof_answers`) displayed as a readable list.
- Compare button opens a side-by-side modal: left = staff description, right = claimant answers. Helps staff judge if answers match.

### Action Buttons (contextual per status)

- **UNMATCHED:** "Search Registry Manually" button + "Edit Case" button.
- **MATCHED/NOTIFIED:** "Resend Notification" button.
- **CLAIM_SUBMITTED:** "Send OTP to Claimant" button.
- **VERIFIED:** "Verify Identity at Counter" button (triggers second OTP round for sensitive docs).
- **READY_FOR_PICKUP:** "Mark as Returned" (resolve) button — large, green, prominent.
- **Any status:** "Escalate Case" button (smaller, red, always available).

### Audit Trail Card (collapsed by default)

- Expandable section showing all actions taken on this case: who, what, when.
- E.g. "Case created by Officer Marie — 15 Jan 2025 09:45" → "Registry match found — auto" → "Voice call sent to +250788... — DELIVERED."

*Why audit trail visible to staff too: Staff need to see what happened to a case, especially in multi-shift environments where different officers handle the same case.*

## 2.7 — Registry Search Screen

Staff use this to check whether a person is in the People Registry before or during case handling, and to add new entries on the spot.

### Search Panel

- Search input — accepts document number (any type) or full name. Placeholder: "Enter National ID, Passport, or Driving Licence number."
- Document type filter chips: ALL | NATIONAL_ID | PASSPORT | DRIVING_LICENCE | OTHER.
- "Search" button + auto-triggers after 500ms pause in typing.

### Search Results

- Each result card shows: full name, document type badge, phone (tappable), email (tappable), source badge (BULK_IMPORT or MANUAL).
- Registered by and date shown for MANUAL entries.
- "Link to Case" button on each result — if staff came from a case, this links the registry entry to that case and triggers notification.

### Add to Registry (FAB button or empty state CTA)

- "Add New Person" floating action button — opens Add to Registry form.
- Form fields: Document Type (dropdown), Document Number, Full Name, Phone (+250 prefix auto-added), Email (optional).
- Duplicate detection: if `document_number` already exists, shows warning: "This number already has a registry entry — do you want to view it instead?"
- "Save to Registry" button — on success shows green toast and returns to search with the new entry highlighted.

## 2.8 — Notifications Screen (Bell icon)

- List of system alerts for the logged-in staff member's district.
- Alert types: "New claim submitted on case RWF-xxxx," "Voice call failed — retry needed," "Case escalated by supervisor," "New case matched in registry."
- Unread alerts shown with blue dot. Tap to mark as read.
- "Mark all as read" button at top.
- Each alert tappable — navigates directly to the relevant case.

## 2.9 — Profile / Settings Screen

- Staff name, email, role badge, assigned district.
- "Change Password" option — current password + new password + confirm. Submit calls server.
- "Language" selector — English, Kinyarwanda, French (Phase 2).
- "About" section — app version, server status indicator (green dot if API reachable).
- "Logout" button — clears JWT from secure storage, returns to login.

---

# SECTION 3 — ADMIN / SUPERVISOR PANEL (Flutter Web)

This is a web-based panel, full-width browser layout. It combines both the Supervisor role (approve claims, oversee staff, see all districts) and the Admin role (create users, manage registry, configure system). The sidebar navigation reflects role — Admins see all menu items, Supervisors see all except User Management and System Config.

## 3.1 — Sidebar Navigation Structure

Left sidebar — always visible on desktop, collapsible to icon-only mode. Top shows logged-in user avatar, name, and role badge.

| Menu Item | Icon | Role Access | Description |
|---|---|---|---|
| **Dashboard** | 📊 | Supervisor + Admin | System-wide overview. |
| **All Cases** | 📋 | Supervisor + Admin | Full case list, all districts. |
| **Pending Approvals** | ⏳ (badge count) | Supervisor + Admin | Claims awaiting supervisor approval. |
| **People Registry** | 👥 | Supervisor + Admin | View, search, edit, bulk import. |
| **Inventory** | 📦 | Supervisor + Admin | IN/OUT ledger and reconciliation. |
| **Reports** | 📈 | Supervisor + Admin | All analytics and charts. |
| **Audit Log** | 🔍 | Supervisor + Admin | Full system action history. |
| **User Management** | 🔑 | Admin only | Create/edit/deactivate staff accounts. |
| **Settings** | ⚙️ | Admin only | System config, district list, item types. |

## 3.2 — Dashboard Screen

The Admin/Supervisor dashboard is system-wide — not scoped to a single district. It gives supervisors the full operational picture at a glance.

### Top KPI Cards Row (6 cards)

- Total Open Cases — all cases not yet RESOLVED or ARCHIVED.
- Unmatched Cases — cases with no registry match yet. High number = registry needs updating.
- Pending Approvals — sensitive document claims waiting for supervisor sign-off. Red badge if > 0.
- Items in Storage — current inventory count (IN entries minus OUT entries).
- Notifications Failed — count of FAILED voice/SMS notifications. Highlights Twilio issues.
- Resolved This Month — monthly resolution count. Green.

*Why 6 KPIs: Unlike the Staff Dashboard (4 cards, own district), the supervisor needs visibility into notification failures and inventory — two things staff cannot fix.*

### Charts Row (below KPIs)

- Bar Chart — Cases by District: x-axis = district names, y-axis = case count. Shows which districts are most active.
- Pie / Donut Chart — Cases by Item Type: shows proportional breakdown of what gets lost most.
- Line Chart — Weekly Case Volume (last 8 weeks): shows trends — is the system growing?

### Pending Approvals Alert Table (below charts)

- Table of the latest 5 sensitive document claims awaiting approval. Columns: Reference Code, Item Type, Claimant Name, Submitted At, OTP Verified.
- "Review" button on each row — navigates directly to claim detail.
- Empty state: green banner — "No pending approvals."

### Recent Activity Feed (right column — 2-column layout on wide screens)

- System-wide activity: last 15 audit log entries shown as a timeline.
- Each entry: action type icon, description, user, time ago.
- "View Full Audit Log" link at bottom.

## 3.3 — All Cases Screen

Same concept as Staff Cases List but with all districts visible and more filtering power.

### Advanced Filter Bar

- District filter — dropdown with all 30 Rwanda districts + "All Districts."
- Sector filter — auto-populates based on selected district.
- Status filter — multi-select chips (can filter for multiple statuses at once, e.g. MATCHED + NOTIFIED).
- Item Type filter — same as staff but includes all types.
- Item Category filter — SENSITIVE_DOCUMENT | GENERAL_ITEM | ALL.
- Date Range — Found From / Found To date pickers.
- Created By filter — dropdown of all staff members.
- Search bar — reference code, document number, description keyword.
- "Export to CSV" button — exports filtered results as a downloadable CSV file.

### Cases Table (web layout — not cards)

- Column headers: Ref Code | Item Type | Category | District | Status | Found Date | Matched | Created By | Actions.
- Status column: colored badge.
- Matched column: ✔ or ✘ icon.
- Actions column: quick buttons — View, Notify, Escalate (contextual).
- Sortable columns: click header to sort ascending/descending.
- Pagination: 25 rows per page with page navigation.

## 3.4 — Pending Approvals Screen

The most time-sensitive screen for supervisors. Sensitive document claims cannot proceed to READY_FOR_PICKUP without supervisor action here.

### Filter Tabs (top)

- PENDING | APPROVED | REJECTED — tab switcher.
- Item type filter chips: All | Passport | Driving Licence | Bank Card | Student Card.

### Approval Cards (each pending claim shows)

- Left: Case reference code, item type badge, found district.
- Center: Claimant name, phone number, OTP verified badge (green tick = verified, red X = not yet).
- Right: Submission timestamp, time since submission.
- "Review" button — opens the Claim Review drawer/modal.

### Claim Review Drawer (opens on "Review")

- Two-panel layout (side-by-side on wide screen, stacked on narrow):
- **LEFT PANEL — "What Staff Recorded":** item type, full description, photo (if uploaded), document number (full — supervisor can see it).
- **RIGHT PANEL — "What Claimant Answered":** claimant name, phone, answers to each verification question displayed as a readable list.
- Comparison note area — text field where supervisor can write notes before approving/rejecting.
- "Approve Release" button — large, green. Changes case status to READY_FOR_PICKUP. Logs supervisor ID + timestamp. Sends notification to claimant that they can pick up.
- "Reject Claim" button — red. Opens reason input (mandatory). Changes claim status to REJECTED. Sends rejection SMS to claimant via Twilio.
- "Escalate" button — marks case as ESCALATED for further investigation.

*Why supervisor sees full document number here: This is the approval gate. The supervisor must be able to verify that the claimed document matches the found one. This is the most sensitive action in the system — it must be done by someone with accountability.*

## 3.5 — People Registry Screen

Full management of the People Registry database. This screen is the primary tool for populating and maintaining the matching backbone of the system.

### Search & Filter Bar

- Search input — searches `document_number`, `full_name`, `phone`.
- Document Type filter — dropdown: All | National ID | Passport | Driving Licence | Student Card | Bank Card.
- Source filter — All | Bulk Import | Manual | Self-Registered.
- Date Range filter — registered between dates.

### Registry Table

- Columns: Document Type | Document Number (masked) | Full Name | Phone | Email | Source | Registered By | Date | Actions.
- Document number shown masked by default. "Reveal" icon button — requires supervisor role, logs the reveal action in audit log.
- Actions per row: Edit (pencil icon), View Linked Cases (chain icon).
- "View Linked Cases" — shows all found cases where this person was the matched owner.

### Add Single Entry button (top right)

- Opens a side drawer form: Document Type, Document Number, Full Name, Phone, Email.
- Duplicate check runs on submit. Shows confirmation before saving.

### Bulk Import button (top right, Admin only)

- Opens a modal with: file upload area (CSV only), download template button ("Download CSV template").
- Template CSV has headers: `document_number, document_type, full_name, phone, email`.
- After file selection: "Preview" button shows first 5 rows before committing.
- Progress bar during import. On completion: "Imported 1,234 records. 56 duplicates skipped. 3 errors — download error report."
- "Download Error Report" — CSV of rows that failed with reason column.

*Why the error report: Bulk imports from institutional data will never be 100% clean. Staff need to fix errors manually.*

## 3.6 — Inventory Screen

Tracks sensitive document physical stock like a ledger. Every item has an IN entry when found and an OUT entry when returned.

### Reconciliation Summary Table (top)

- Row per item type: National ID | Passport | Driving Licence | Bank Card | Student Card.
- Columns: Item Type | Total IN | Total OUT | Currently In Storage | Discrepancy.
- Discrepancy column: shows red if OUT > IN (data error), green if balanced.

*Why reconciliation: This is the accountability tool. If 10 passports were received (IN) and 11 were marked returned (OUT), that's a data error or a security incident.*

### Ledger Transaction Table (below)

- Filterable by: item type, movement type (IN/OUT), district, date range, `handled_by` staff member.
- Columns: Case Ref | Item Type | District | Movement | Handled By | Notes | Timestamp.
- Each row tappable — navigates to the case detail.
- "Export Ledger" button — downloads filtered transactions as CSV.

## 3.7 — Reports Screen

Analytics and reporting for operational oversight. All charts have a date range selector at the top that applies to all charts simultaneously.

### Date Range Selector (global, top of screen)

- Preset buttons: Today | This Week | This Month | This Quarter | Custom Range.
- Custom Range — two date pickers (From / To).

### Report Sections

- Cases by District — horizontal bar chart. Each bar = one district. Color-coded by case density. Clicking a bar drills down to that district's case list.
- Cases by Sector — secondary bar chart. Auto-filters when a district is selected above.
- Cases by Item Type — donut chart. Hover/tap a segment shows count and % of total.
- Cases by Status — stacked bar chart showing status distribution over time (weekly).
- Resolution Time — line chart: average days from CASE_CREATED to RESOLVED, per week. Shows operational efficiency trend.
- Notification Success Rate — two bar groups: DELIVERED vs FAILED per channel (Voice, SMS, Email). Identifies if Twilio has issues.
- Staff Activity — table: staff name | cases created | cases resolved | avg resolution time. Sortable.
- Monthly Summary Table — printable/exportable table: month | total cases | resolved | pending | avg resolution days.
- "Export All Reports" button — downloads a PDF or CSV summary of all report data for the selected period.

## 3.8 — Audit Log Screen

A full chronological record of every action taken in the system. Immutable — no edits or deletes allowed. This is the legal accountability trail.

### Filter Bar

- Search input — filter by case reference code, user name, action keyword.
- Action Type filter — multi-select: CASE_CREATED | NOTIFICATION_SENT | OTP_VERIFIED | CASE_RESOLVED | USER_LOGIN | REGISTRY_ADDED | CLAIM_APPROVED | CLAIM_REJECTED | DOCUMENT_REVEALED.
- User filter — dropdown of all staff/supervisor accounts.
- Date Range picker.

### Log Table

- Columns: Timestamp | User | Role | Action | Case Ref | Details | IP Address.
- Details column — expandable: shows the full JSON snapshot (e.g. status changed from MATCHED to NOTIFIED).
- Color-coded action type badges: green for positive (RESOLVED, VERIFIED), amber for informational (CREATED, SENT), red for sensitive (DOCUMENT_REVEALED, CLAIM_REJECTED).
- "Export Audit Log" — downloads full log as CSV for compliance.

## 3.9 — User Management Screen (Admin only)

Create and manage all staff and supervisor accounts. Only users with the ADMIN role can access this screen.

### Users Table

- Columns: Name | Email | Role | District | Status (Active/Inactive) | Created | Last Login | Actions.
- Status badge — Active (green) or Inactive (grey, soft-disabled).
- Actions: Edit (pencil), Deactivate/Reactivate (toggle icon), Reset Password (key icon).
- Role filter chips: All | Staff | Supervisor | Admin.
- District filter — dropdown.

### "Add New User" button (top right)

- Form fields: Full Name, Email, Role (dropdown: Staff | Supervisor | Admin), District (dropdown), Temporary Password.
- "Send Welcome Email" checkbox — if checked, Nodemailer sends login credentials to new staff member.
- Role description shown below the role dropdown — helps admin understand what they're granting.

### Edit User Drawer

- Edit name, email, district. Cannot downgrade own role.
- "Reset Password" — generates a temporary password and optionally emails it.
- "Deactivate" — soft-deletes (`sets is_active = false`). All their cases and audit entries remain intact.

*Why soft-delete only: If a staff member is fired, their historical actions must remain in the audit log. Hard-deleting would create orphaned audit records.*

## 3.10 — Settings Screen (Admin only)

- District List — view/add/remove districts and sectors (system configuration).
- Item Types — manage the list of item types available in case creation dropdowns.
- Notification Templates — edit the TTS voice script template and SMS message template used by Twilio.
- OTP Settings — configure OTP expiry time (default 10 minutes) and max attempts (default 3).
- Archive Policy — configure how many days before UNMATCHED cases are auto-archived (default 90).

---

# SECTION 4 — PUBLIC PORTAL (Flutter Web)

The Public Portal is for citizens — ordinary people who lost something and want to find it. It requires NO account creation and NO login. The design must be extremely simple, stress-free, and accessible. Many users will be stressed, elderly, or unfamiliar with technology. Every screen must have one clear purpose and minimal friction.

## 4.1 — Navigation Structure

Minimal top navigation bar. No sidebar. No complex menus. Citizens are task-focused — they want to find their item and leave.

| Nav Item | What it shows |
|---|---|
| **Home** | Landing page with the main search bar. |
| **How It Works** | Simple 4-step explanation of the process: Found → Recorded → Notified → Pick Up. |
| **Check Claim Status** | Enter reference code to check where a submitted claim stands. |
| **Contact** | Pickup office locations and phone numbers per district. No email form — directs to offices. |
| **Language Toggle** | EN \| FR \| RW (Kinyarwanda) — top-right, always visible. Phase 2 feature. |

## 4.2 — Landing / Search Page

This is the most important screen in the entire public portal. The vast majority of visitors land here, type one thing, and either find their item or don't. It must be immediately clear what to do.

### Hero Section (top, full width)

- Large headline: "Did you lose something?" — in English, French, and Kinyarwanda rotating or always visible.
- Subline: "Search our database of found items across Rwanda."
- Visual: simple illustration of common lost items (ID card, wallet, phone, keys).

### Search Bar (center, prominent)

- Single large input — placeholder text: "Enter your National ID number, Passport number, or Reference Code."
- Large "Search" button — amber color, full width on mobile.
- Below the bar: helper text — "Tip: If you lost a wallet or phone, use the Reference Code from the SMS you may have received."
- Input accepts: National ID number, Passport number, Driving Licence number, Reference Code (RWF-XXXX-XXXXX format).
- No document type selector needed — the server detects which type by format.

*Why single search input: Citizens don't want to choose document type from a dropdown when they're stressed. Let the server figure it out from the input format.*

### Search Results (below search bar — replaces hero)

- If found: green card appears showing masked result:
  - "Your National ID ending in ****5678 was found in Gasabo District, Kigali on 15 Jan 2025."
  - Reference code shown prominently.
  - Pickup point name and address.
  - "Claim This Item" button — amber, large.
- If not found: soft amber card:
  - "We don't have a record of this item yet. Items are usually recorded within 24 hours of being found."
  - "Try again later or contact your nearest district office."
  - Link to Contact page with office numbers.
- Multiple results (e.g. same person had two items found): shows a card for each result, each with its own Claim button.

*Why masked results: Full document numbers must never be shown publicly. The masked result confirms it's their item without exposing the full number to anyone watching the screen.*

## 4.3 — Claim Submission Flow

Multi-step process. Breaking it into steps reduces cognitive load and makes the OTP step feel natural rather than jarring.

### Step 1 — Your Contact Details

- Full Name input — text field. Placeholder: "Your full name as on your ID."
- Phone Number input — with +250 prefix pre-filled, user enters the rest. This is where the OTP will be sent.
- Explanation text below: "We will send a 6-digit code to this number to verify your identity."
- "Continue" button → proceeds to Step 2.

### Step 2 — Prove Ownership (for General Items only — skipped for documents)

- For general items (wallet, bag, phone, etc.) — the server returns ownership verification questions generated from the staff description.
- Questions shown one at a time or as a form:
  - "What color is the item?"
  - "Describe any unique marks or labels."
  - "What was inside the wallet?" (if item is a wallet)
- Text input for each answer. No multiple choice — free text forces the real owner to recall details, not guess.
- Submit answers → `POST /public/cases/{id}/claim` with `proof_answers`.

*Why free text: Multiple choice answers could be guessed. Free text answers require genuine knowledge of the item.*

### Step 3 — OTP Verification

- Screen shows: "We sent a 6-digit code to +250 7** *** 456" (phone number partially masked for privacy).
- 6-digit PIN input — using a pinput-style widget: 6 individual boxes side by side.
- "Verify" button.
- "Resend code" link — active after 60-second countdown. Resend triggers Twilio Verify again.
- Wrong code: red shake animation on the input boxes + counter: "2 attempts remaining."
- 3 wrong attempts: input disabled, message: "Too many failed attempts. Please wait 10 minutes or contact a district office."

*Why 3-attempt limit: Prevents brute-force guessing of OTP codes. Combined with Twilio Verify's own rate limits, this makes OTP interception very difficult.*

### Step 4 — Claim Submitted Confirmation

- Green success screen: "Your claim has been submitted!"
- Shows: Reference code (large, prominent), Pickup point name and address, Office hours note.
- For sensitive documents: "Your claim is being reviewed by a supervisor. You will receive an SMS when it is approved."
- For general items: "A staff member will contact you within 24 hours to confirm your claim."
- "Save Reference Code" button — copies reference code to clipboard + offers to share via native share sheet.
- "Check Status Later" button — saves the reference code and navigates to claim status screen.

## 4.4 — Check Claim Status Screen

For users who already submitted a claim and want to check progress. Also accessible from the SMS notification link.

- Reference code input — pre-filled if coming from a deep link in the SMS.
- "Check Status" button.
- Result shows a visual status tracker — a step indicator like a progress bar:
  - Step 1: Claim Submitted ✔
  - Step 2: Under Review (amber spinner if current, ✔ if past)
  - Step 3: Approved — Ready for Pickup (shown when status = READY_FOR_PICKUP)
  - Step 4: Resolved (shown when RESOLVED)
- READY_FOR_PICKUP state shows pickup office address prominently + bring-your-ID reminder.
- REJECTED state shows: "Your claim was not approved. Reason: [reason text]. Please visit the district office in person."

## 4.5 — "How It Works" Page

A static informational page. Especially important for first-time users who don't know what the system does.

- Step 1 — "Item Found" card: "A staff member finds your item and records it in our system."
- Step 2 — "You Get Notified" card: "If your item has an ID number, you receive an automatic voice call and SMS."
- Step 3 — "Submit Your Claim" card: "Use the search bar to find your item and submit a claim with OTP verification."
- Step 4 — "Pick Up Your Item" card: "Visit the specified district office with your ID to collect your item."
- FAQ accordion at the bottom:
  - "What if I didn't receive a call?" — Check the search bar using your ID number.
  - "How long are items kept?" — Up to 90 days before archiving.
  - "I can't come to the office myself — what do I do?" — Contact the district office directly.
  - "Is my information safe?" — brief privacy statement.

## 4.6 — Contact Page

- List of district office locations with: District name, Office address, Phone number (tappable on mobile), Operating hours.
- Search by district — dropdown filter.
- No email contact form — intentional. Directs users to phone or in-person, which provides better verification.
- General helpline number shown at top in large text for easy reading.

---

# SECTION 5 — SHARED UI PATTERNS & DESIGN RULES

## 5.1 — Status Badge Colors (consistent across all portals)

| Status | Color | Meaning for the UI |
|---|---|---|
| **UNMATCHED** | #9E9E9E — Grey | No action taken yet. Neutral signal. |
| **MATCHED** | #1A6B8A — Blue | Registry found. Positive — about to notify. |
| **NOTIFIED** | #F5A623 — Amber | Owner contacted. Waiting for response. |
| **CLAIM_SUBMITTED** | #E67E22 — Orange | Action needed. Claimant waiting. |
| **VERIFIED** | #27A69A — Teal | Identity confirmed. Almost done. |
| **READY_FOR_PICKUP** | #2980B9 — Mid blue | Approved. Owner can collect. |
| **RESOLVED** | #27AE60 — Green | Closed successfully. |
| **ESCALATED** | #C0392B — Red | Requires urgent attention. |
| **ARCHIVED** | #78909C — Blue-grey | Expired — no further action. |

## 5.2 — Empty States

Every list screen must have a designed empty state — never a blank screen. Empty states guide the user on what to do next.

- No cases found with current filters → Illustration + "No cases match your filters. Try adjusting the filters above."
- No pending approvals → Green tick + "All claims have been reviewed."
- Registry search returns nothing → "No match found. Would you like to add this person to the registry?" with Add button.
- Public search returns nothing → "Item not recorded yet. Try again later or contact your district office."

## 5.3 — Error Handling UI

- Network error (server unreachable) → Red banner at top of screen: "Connection issue. Check your internet and try again." Retry button.
- Form validation errors → Inline red text below each invalid field. Field border turns red. Submit button stays disabled.
- Server error (500) → Full-screen error state with a "Try Again" button. Error code shown in small text for support.
- Session expired (JWT timeout) → Auto-redirect to login with amber toast: "Your session expired. Please sign in again."

## 5.4 — Loading States

- Button loading: spinner icon replaces button label text. Button disabled during loading.
- List loading: skeleton cards (grey shimmer placeholders) while data fetches — better than a spinner for lists.
- Full-screen operations (bulk import): progress bar with percentage + estimated time.
- Search results: small inline spinner next to search bar while querying.

## 5.5 — Confirmation Dialogs

Destructive or irreversible actions must always show a confirmation dialog before executing.

- "Approve Claim" → "Are you sure you want to approve this release? This will authorize the owner to pick up the item."
- "Reject Claim" → "Reject this claim? The claimant will be notified. This cannot be undone." Reason text field required.
- "Resolve Case" → "Confirm you have physically handed the item to the verified owner."
- "Deactivate User" → "Deactivate [Name]'s account? They will be unable to log in. Their case history is preserved."
- "Reveal Document Number" → "You are about to view the full document number. This action will be logged."

## 5.6 — Accessibility Rules

- All touch targets minimum 48x48 dp (Flutter Material default).
- Color is never the ONLY indicator — status badges always include text labels (not just color).
- All inputs have visible labels — not just placeholder text (placeholder disappears on type).
- Font sizes: body text minimum 14sp, labels minimum 12sp.
- High contrast mode: all primary text on white backgrounds meets WCAG AA contrast ratio.

---

# SECTION 6 — SCREEN COUNT SUMMARY

| Portal | Screen Count | Key Differentiator |
|---|---|---|
| **Staff Mobile App** | 9 screens — (Login, Dashboard, Case List, Create Case, Case Detail, Registry Search, Add to Registry, Notifications, Profile) | Mobile-first. Task completion focused. Creates data, triggers actions. |
| **Admin/Supervisor Panel** | 9 screens — (Dashboard, All Cases, Pending Approvals, Registry, Inventory, Reports, Audit Log, User Management, Settings) | Web-first. Oversight + approval focused. Sees everything, approves sensitive releases, manages system. |
| **Public Portal** | 5 screens — (Landing/Search, Claim Submission Flow (3 steps), Claim Status, How It Works, Contact) | No account. Maximum simplicity. Citizens search, claim, verify, get pickup instructions. |

---

*End of UI Plan — Rwanda Lost & Found System | 23 screens across 3 portals, every input and feature documented.*





# UI Architecture Blueprint — Rwanda Lost & Found System

> Complete UI specification for every screen, input, filter, navigation, and component across all three portals.

---

## Portal Overview

The system has **3 portals** (not 4) — served from a single Flutter codebase, routed by JWT role:

| Portal | Route | Who Uses It | Purpose |
|---|---|---|---|
| **Admin/Supervisor** | `/admin` | ADMIN and SUPERVISOR roles | Manage the entire system — users, registry, claims approval, reports, audit, inventory |
| **Staff** | `/staff` | STAFF role | Field operations — create cases, search registry, add people, verify/resolve, view inventory |
| **Public** | `/public` | Citizens (no login) | Search for lost items, submit claims, verify via OTP, get pickup instructions |

> [!IMPORTANT]
> Admin and Supervisor share **one portal** (`/admin`). The only difference is that sidebar items exclusive to ADMIN (like "User Management") are hidden from SUPERVISOR users via a role check: `if (auth.role == 'ADMIN')`.

---

## 1. Login Screen (`/login`)

**Purpose**: Single entry point for Staff, Supervisor, and Admin users. Public portal is accessed without login.

### Layout

| Element | Details |
|---|---|
| **Structure** | Split layout: left hero panel (gradient `#1A6B8A` → `#27A69A`) + right form panel (white) |
| **Responsive** | On narrow screens (`<680px`), stacks vertically: hero on top, form below |

### Hero Panel (Left Side)

| Element | Details |
|---|---|
| App icon + title | `Icons.find_in_page` (amber) + "Rwanda Lost & Found" heading |
| Subtitle text | Brief system description |
| Feature badges | 3 rows: "Secure OTP-Verified Claims", "All 30 Rwanda Districts", "Public + Staff + Admin/Supervisor Portal" |
| "Open Public Portal" link | Bottom of panel (hidden on narrow screens) |

### Form Panel (Right Side)

| Element | Type | Details |
|---|---|---|
| **"Welcome back"** heading | Text | Title + subtitle |
| **Email** | `TextFormField` | `labelText: 'Email address'`, `prefixIcon: email_outlined`, validates non-empty |
| **Password** | `TextFormField` | `obscureText` toggle via suffix eye icon, validates non-empty |
| **Sign In** button | `ElevatedButton` | Full-width, primary color, shows spinner when busy |
| **Quick Demo** divider | `Divider` + text | Separates the form from demo shortcuts |
| **Demo Chips** | `InkWell` chips | Two chips: "Admin/Supervisor" → fills `admin@lostfound.rw`, "Staff" → fills `staff@lostfound.rw`, both with `Passw0rd!` |
| **Open Public Portal** | `OutlinedButton` | Navigates to `/public` without login |

### Login Flow

1. User enters email + password → presses Sign In
2. `POST /auth/login` → receives JWT token
3. Router checks role from JWT:
   - `ADMIN` or `SUPERVISOR` → routes to `/admin`
   - `STAFF` → routes to `/staff`

---

## 2. Admin/Supervisor Portal (`/admin`)

**Who**: Users with role `ADMIN` or `SUPERVISOR`

### Shell & Navigation

| Element | Details |
|---|---|
| **AppBar** | Background: `#1A6B8A`. Title: "Admin/Supervisor Portal" with app icon. Right side: user name + role, Logout button |
| **Sidebar** (≥700px) | Fixed 220px white sidebar. Top: user avatar + name + role card. Below: scrollable navigation list |
| **Bottom nav** (<700px) | `NavigationBar` at bottom with same destinations |

### Sidebar Navigation Items

| # | Icon | Label | Visible To | Page |
|---|---|---|---|---|
| 1 | `dashboard` | Dashboard | ALL | System overview with stats |
| 2 | `assignment` | All Cases | ALL | Complete case table |
| 3 | `fact_check` | Claims Review | ALL | Pending claims needing approval |
| 4 | `analytics` | Reports | ALL | Status breakdown + resolution time |
| 5 | `inventory_2` | Inventory | ALL | Storage reconciliation |
| 6 | `manage_accounts` | Users | **ADMIN only** | Create/manage staff accounts |
| 7 | `contacts` | Registry | ALL | People Registry management |
| 8 | `history` | Audit Logs | ALL | Searchable action history |

> [!NOTE]
> The "Users" nav item (row 6) is conditionally shown: `if (isAdmin)`. This is the **only difference** between ADMIN and SUPERVISOR views in this portal. Supervisors see 7 nav items; Admins see 8.

---

### 2.1 Dashboard Page

**Purpose**: Bird's-eye view of the entire system. Answers: "How many cases exist in each status? Which districts have the most cases? What's in storage?"

#### UI Components

| Component | Type | Data Source | Contents |
|---|---|---|---|
| **Section title** | Text | Static | "System Overview" (`fontSize: 22, fontWeight: w800`) |
| **Case Status Overview** card | Card with `Wrap` of tiles | `GET /reports/cases?groupBy=status` | One 170px tile per status (9 total). Each shows: `StatusChip` label + count number + "cases" label. Statuses: UNMATCHED, MATCHED, NOTIFIED, CLAIM_SUBMITTED, VERIFIED, READY_FOR_PICKUP, RESOLVED, ESCALATED, ARCHIVED |
| ↳ Header action | Text + `IconButton` | Computed | "Total: {sum}" + refresh button |
| **Cases by District** card | Card with `ListTile` column | `GET /reports/cases?groupBy=district` | Each row: district name (left) + case count (right) |
| **Inventory Reconciliation** card | Card with `ListTile` column | `GET /reports/inventory` | Each row: item type, "IN {n} • OUT {n}" subtitle, "{n} in stock" trailing badge |

#### Why These Metrics

- **Status breakdown** — tells admin exactly how many cases are stuck at each stage, highlights bottlenecks
- **District breakdown** — shows geographical distribution, helps allocate staff
- **Inventory** — instant stock check for sensitive documents (is anything missing?)

---

### 2.2 All Cases Page

**Purpose**: View every case in the system — not filtered by district or creator. Supervisors need full visibility.

#### UI Components

| Component | Type | Details |
|---|---|---|
| **Card title** | Text | "All Cases ({count})" |
| **Refresh button** | `IconButton` | Reloads case list |
| **Case list** | `ListView` in 500px box | Scrollable list of all cases |
| Each case row | `ListTile` | Title: `{referenceCode} • {title}`. Subtitle: `{itemType} • {district}/{sector}`. Trailing: `StatusChip` |

#### What's Missing (Needs to Be Added)

| Feature | Why |
|---|---|
| **Status filter dropdown** | Admin needs to filter by UNMATCHED, NOTIFIED, etc. — currently no filter on this page |
| **District filter dropdown** | Filter cases by Rwandan district |
| **Sector filter dropdown** | Cascading from district selection |
| **Item type filter** | Filter by NATIONAL_ID, PASSPORT, WALLET, etc. |
| **Date range picker** | Filter by `found_date` range |
| **Search text field** | Search by reference code, title, or document number |
| **Case detail dialog** | Click a case row → opens detail dialog with full info + action buttons (like Staff portal has) |
| **Export button** | Download cases as CSV/Excel for reporting |
| **Pagination controls** | Currently loads 300 at once — needs proper next/prev paging |

---

### 2.3 Claims Review Page

**Purpose**: Supervisor reviews pending claims — especially for sensitive documents that require approval before release.

#### UI Components

| Component | Type | Details |
|---|---|---|
| **Card title** | Text | "Pending Claims ({count})" |
| **Refresh button** | `IconButton` | Reloads list |
| **Empty state** | Text | "No pending claims." when empty |
| **Pending list** | `ListView` in 500px box | Cases with status `CLAIM_SUBMITTED` or `VERIFIED` |
| Each row | `ListTile` | Title: `{referenceCode} • {itemType}`. Subtitle: case title |
| **Reject button** | `OutlinedButton` (red) | Sends `POST /cases/{id}/claims/reject` |
| **Approve button** | `ElevatedButton` (primary) | Sends `POST /cases/{id}/claims/approve` |

#### What's Missing (Needs to Be Added)

| Feature | Why |
|---|---|
| **Claim detail expansion / dialog** | Supervisor needs to see side-by-side: claimant's `proof_answers` vs. staff-recorded description. Without this, approval is blind |
| **Claimant info display** | Show claimer's name, phone, OTP verification status |
| **Case photo** | If photo was uploaded, show it so supervisor can verify |
| **Rejection reason input** | Currently hardcoded "Rejected by supervisor" — needs a text field |
| **Filter** by sensitivity | Show only SENSITIVE_DOCUMENT claims (which require approval) vs general items |

---

### 2.4 Reports Page

**Purpose**: Analytics — see patterns, identify bottlenecks, measure performance.

#### UI Components

| Component | Type | Data Source |
|---|---|---|
| **Cases by Status** card | `ListTile` column | `GET /reports/cases?groupBy=status` |
| **Avg Resolution Time** card | Single stat tile | `GET /reports/resolution-time` → shows `overall_avg_days` |

#### What's Missing (Needs to Be Added)

| Feature | Why |
|---|---|
| **Cases by District** chart | Visual bar chart instead of just numbers |
| **Cases by Item Type** chart | Pie chart showing distribution |
| **Monthly trends** line chart | Cases created over time |
| **Staff Performance** table | Cases created + resolved per staff member |
| **Notification Success Rate** | % of voice calls/SMS delivered vs failed |
| **Date range filter** | All reports should be filterable by time period |
| **Resolution time by item type** | Breakdown — are passports taking longer than wallets? |
| **Resolution time by district** | Which districts are slow? |
| **Export to PDF/CSV** | Printable reports |

---

### 2.5 Inventory Page

**Purpose**: Track sensitive document stock. Ensures no documents are "lost" inside the system.

#### Current UI

| Component | Details |
|---|---|
| Card title | "Storage Inventory" |
| List | Each row: item type icon, type name, "IN {n} • OUT {n}", "{n} in storage" badge |

#### What's Missing

| Feature | Why |
|---|---|
| **Discrepancy highlight** | Red badge when `OUT > IN` — data integrity issue |
| **Drilldown** | Click a type → see individual cases in storage |
| **Date filtering** | Inventory snapshot for specific time periods |
| **Movement history** | Full IN/OUT ledger log (who handled it, when, notes) |

---

### 2.6 User Management Page (ADMIN Only)

**Purpose**: Create and manage staff/supervisor accounts. Only visible to ADMIN role.

#### Current UI

| Component | Type | Details |
|---|---|---|
| **Create User** form | Card (280px on wide, full-width on narrow) | Fields: Full Name, Email, Password (default: `Passw0rd!`), Role dropdown (STAFF / SUPERVISOR / ADMIN) |
| **All Users** list | Card with `ListView` | Each row: avatar, `{name} • {role}`, email subtitle. Trailing: "Deactivate" button (red) or "Inactive" label |

#### What's Missing

| Feature | Why |
|---|---|
| **District assignment** | Staff need a `district` field — currently missing from create form |
| **Edit user** | No way to update name, email, role, or district after creation |
| **Search/filter** | No way to find a specific user by name or filter by role |
| **Reactivate** | No button to reactivate a deactivated user |
| **Password reset** | Admin needs to reset a user's password |
| **Confirmation dialog** | Deactivate should ask "Are you sure?" |

---

### 2.7 Registry Management Page

**Purpose**: View, search, and manage the People Registry — the core matching database.

#### Current UI

| Component | Details |
|---|---|
| Card title | "Registry ({count})" |
| List | Each row: `{full_name} • {document_type}`, subtitle: `{document_number} • {phone}` |

#### What's Missing

| Feature | Why |
|---|---|
| **Search bar** | Filter by document number, name, or phone |
| **Add entry** form | Admin/Supervisor should be able to add registry entries from this portal, not only staff |
| **Edit entry** | Click to update phone, email, name |
| **CSV Bulk Import** | Upload CSV button → `POST /admin/registry/import`. Show import results (added/skipped/errors) |
| **Document type filter** | Filter by NATIONAL_ID, PASSPORT, etc. |
| **Source badge** | Show if entry was BULK_IMPORT, MANUAL, or SELF_REGISTERED |
| **Pagination** | Currently loads 200 — needs proper paging |

---

### 2.8 Audit Log Page

**Purpose**: Full accountability trail — who did what, when, to which case.

#### Current UI

| Component | Details |
|---|---|
| **Search** | Text field for Case ID + "Load" button |
| **Results** | List of audit log entries for that case |

#### What's Missing

| Feature | Why |
|---|---|
| **General search** (not just by case ID) | Search by user, action type, date range |
| **Action type filter** | Filter by CASE_CREATED, NOTIFICATION_SENT, OTP_VERIFIED, CASE_RESOLVED, etc. |
| **User filter** | Show logs for a specific staff member |
| **Date range filter** | Narrow to specific time period |
| **Export** | Download audit logs as CSV |
| **Auto-load recent** | Show recent logs by default without requiring a case ID |
| **IP address display** | Show client IP for security analysis |
| **Details expansion** | Expand a row to see full `details` JSON (old → new status, channels, etc.) |

---

## 3. Staff Portal (`/staff`)

**Who**: Users with `STAFF` role — field staff who find items and manage cases day-to-day.

### Shell & Navigation

| Element | Details |
|---|---|
| **AppBar** | Background: `#1A6B8A`. Title: "Staff Portal". Right: user name + district, Logout button |
| **Sidebar** (≥700px) | Same layout as Admin sidebar but different nav items |
| **Bottom nav** (<700px) | `NavigationBar` |

### Sidebar Navigation Items

| # | Icon | Label | Page |
|---|---|---|---|
| 1 | `dashboard` | Dashboard | Quick snapshot of staff's workload |
| 2 | `list_alt` | Case List | Their cases with filter + action buttons |
| 3 | `add_box` | Create Case | Form to record a found item |
| 4 | `person_search` | Registry Search | Look up a person by document number |
| 5 | `person_add` | Add Registry | Register a new person on-the-spot |
| 6 | `inventory_2` | Inventory | View IN/OUT stock summary |
| 7 | `account_circle` | Profile | Staff member's own info |

---

### 3.1 Staff Dashboard

**Purpose**: Quick "at a glance" view for a field worker starting their day.

#### Current UI

| Component | Type | Details |
|---|---|---|
| **Title** | Text | "Today's Snapshot" |
| **Metric cards** | 4x `Wrap` cards (220px each) | Total Cases, Unmatched, Pending Pickup, Resolved. Each: icon badge + large number + label |

#### How It Differs from Admin Dashboard

| Aspect | Staff Dashboard | Admin Dashboard |
|---|---|---|
| **Scope** | Staff's own cases (currently shows all — should be filtered to staff's district) | System-wide — all districts, all staff |
| **Data shown** | 4 high-level numbers | Full 9-status breakdown, district breakdown, inventory |
| **Purpose** | "What do I need to do today?" | "How is the entire system performing?" |
| **Complexity** | Simple cards | Multi-section with tables |

#### What's Missing

| Feature | Why |
|---|---|
| **Filter to staff's district** | Currently fetches ALL cases — should show only the staff's assigned district |
| **Recent activity** | Last 5 cases created/updated by this staff member |
| **Pending notifications** | Cases that are MATCHED but not yet NOTIFIED |
| **Cases needing action** | Cases where staff needs to verify or resolve (READY_FOR_PICKUP cases) |
| **Quick action buttons** | "Create New Case" and "Search Registry" shortcuts |

---

### 3.2 Case List Page

**Purpose**: Browse and manage cases. Staff interacts with individual cases here.

#### Current UI

| Component | Details |
|---|---|
| **Title** | "Cases" |
| **Status filter** | Dropdown with: All, UNMATCHED, NOTIFIED, CLAIM_SUBMITTED, READY_FOR_PICKUP, RESOLVED |
| **Case list** | `ListView` in 500px box. Each row: `{refCode} • {title}`, subtitle, `StatusChip` trailing |
| **Tap action** | Opens **Case Detail Dialog** |

#### Case Detail Dialog (On Tap)

| Component | Details |
|---|---|
| **Header** | "Case {referenceCode}" + `StatusChip` |
| **Detail rows** | Title, Type, Location (district/sector) |
| **Notifications section** | List of sent notifications: recipient, channel, status |
| **Action buttons** | Notify, Verify, Resolve, Escalate |
| **Close** | TextButton |

#### What's Missing

| Feature | Why |
|---|---|
| **District filter** | Staff in multi-district coverage needs to filter |
| **Item type filter** | Find all passports, all wallets, etc. |
| **Search by reference code** | Quick lookup for a specific case |
| **Case photo display** | Show the uploaded photo in the detail dialog |
| **Matched person info** | Show matched person's name + masked document number |
| **Claim info** | If a claim was submitted, show claimer's answers |
| **Notification history** in dialog | Show full Voice/SMS/Email log with timestamps |
| **Edit case** | Update description, pickup point, etc. |
| **Photo upload** in detail | Add/replace photo after case creation |
| **Status transition rules** | Disable action buttons based on current status (e.g., can't Resolve an UNMATCHED case) |

---

### 3.3 Create Case Page

**Purpose**: Record a newly found item. This is the most important screen for field staff.

#### Current UI

| Component | Type | Details |
|---|---|---|
| **Category** | `DropdownButtonFormField` | SENSITIVE_DOCUMENT / GENERAL_ITEM |
| **Item Type** | `DropdownButtonFormField` | 11 options: NATIONAL_ID through OTHER |
| **Document Number** | `TextFormField` | Only shown when category = SENSITIVE_DOCUMENT. Required for sensitive. |
| **Title** | `TextFormField` | Short description. Required. |
| **Description** | `TextFormField` (3 lines) | Detailed description of the item |
| **District** | `TextFormField` | Defaults to "Gasabo" |
| **Sector** | `TextFormField` | Defaults to "Kimironko" |
| **Pickup Point** | `TextFormField` | Defaults to "District Service Desk" |
| **Found Date** | `DatePicker` via `InputDecorator` | Defaults to today |
| **Create Case** button | `ElevatedButton` | Sends `POST /cases` |

#### What's Missing

| Feature | Why |
|---|---|
| **District/Sector dropdowns** | Currently plain text inputs — should use Rwanda's 30 districts + nested sectors as searchable dropdowns |
| **Photo upload** | Camera/gallery picker → `POST /cases/{id}/photo`. Critical for general items (wallets, bags) |
| **Auto-match indicator** | After save, show immediate feedback: "✅ Match found — owner: Jean Mukiza" or "⚠ No match found" |
| **Category-based item type filtering** | When SENSITIVE_DOCUMENT is selected, only show doc types; when GENERAL_ITEM, only show general types |
| **Description prompts** | For general items, show helper text: "Include: color, brand, unique marks, contents" |
| **Success state** | Clear the form and show confirmation with the new reference code |

---

### 3.4 Registry Search Page

**Purpose**: Staff looks up a person in the People Registry by document number before/after creating a case.

#### Current UI

| Component | Details |
|---|---|
| **Search field** | "Search by document number" + Search button |
| **Results list** | Each row: `{full_name} • {document_type}`, subtitle: `{document_number} • {phone}` |
| **Empty state** | "No results." |

#### What's Missing

| Feature | Why |
|---|---|
| **Search by name** | Staff may know the person's name but not the exact document number |
| **Link to case** | From a registry result, ability to directly link it to an unmatched case |
| **Show related cases** | When viewing a person, show any cases already linked to them |

---

### 3.5 Add Registry Page

**Purpose**: On-the-spot registration — owner arrives at the office, staff registers them.

#### Current UI

| Component | Details |
|---|---|
| **Document Type** dropdown | NATIONAL_ID, PASSPORT, DRIVING_LICENCE, BANK_CARD, STUDENT_CARD, OTHER |
| **Document Number** | Required text field |
| **Full Name** | Required text field |
| **Phone** | Required, placeholder "+250..." |
| **Email** | Optional text field |
| **Save Entry** button | Sends `POST /admin/registry` |

#### What's Missing

| Feature | Why |
|---|---|
| **Phone validation** | Should enforce E.164 format `+250XXXXXXXXX` |
| **Duplicate check** | Before saving, check if doc number + type already exists |
| **Link to case** | After saving, offer to link to an existing unmatched case |

---

### 3.6 Inventory Summary Page

**Purpose**: Staff checks what sensitive documents are currently in storage at their location.

#### Current UI

- Same as Admin Inventory but read-only
- Falls back to manual calculation from cases if `/reports/inventory` fails

#### What's Missing

| Feature | Why |
|---|---|
| **Filter by district** | Staff should see only their location's inventory |
| **Individual case drilldown** | See which specific items are in stock |

---

### 3.7 Profile Page

**Purpose**: Staff sees their own information.

#### Current UI

| Row | Details |
|---|---|
| Name | Staff member's full name |
| Email | Login email |
| Role | STAFF |
| District | Assigned district |

#### What's Missing

| Feature | Why |
|---|---|
| **Change password** | Staff should be able to update their own password |
| **Activity history** | Recent actions taken by this staff member |

---

## 4. Public Portal (`/public`)

**Who**: Citizens — no login required. Anyone searching for their lost item.

### Shell

| Element | Details |
|---|---|
| **AppBar** | Background: `#1A6B8A`. Title: "Lost & Found System – Rwanda" (shortened on narrow). Actions: language selector dropdown, "Submit Claim" amber button |
| **Language selector** | Dropdown in AppBar with 3 options: English (EN), Français (FR), Kinyarwanda (RW). All UI strings change based on selection |
| **Body** | `SingleChildScrollView` with max-width 1200px centered content |

---

### 4.1 Landing / Search Section

**Purpose**: First thing citizens see. Primary action: search for their lost item.

#### Hero Section

| Element | Details |
|---|---|
| **Welcome heading** | "Welcome to Rwanda's Lost & Found System" (translated per language) |
| **Subtitle** | "Find your lost items and claim them securely." |

#### Search Card

| Component | Details |
|---|---|
| **Tab bar** | 2 tabs: "Document Search" (default) and "General Item Search" |
| **Document Search tab** | Search by National ID number, Passport number, or Reference Code |
| **General Item Search tab** | Search by description keywords (e.g., "blue wallet", "Samsung phone") |
| **Search input** | `TextField` with tab-specific placeholder |
| **Search button** | Amber `ElevatedButton` with search icon |
| **Filters** (below search bar) | 4 filter dropdowns in a `Wrap`: |
| ↳ District | All 30 Rwanda districts + "All Districts" |
| ↳ Sector | Cascading — populated based on selected district |
| ↳ Item Type | 11 types (National ID through Other) + "All Types" |
| ↳ Status | Public-facing statuses only: UNMATCHED, NOTIFIED, CLAIM_SUBMITTED, VERIFIED, READY_FOR_PICKUP, RESOLVED |
| **"Found an item?"** link | Rich text → opens info dialog explaining how to hand in found items |

#### Search Behavior

- **Document Search** → sends `document_number` + `reference_code` + `category=SENSITIVE_DOCUMENT` to `GET /public/cases/search`
- **General Search** → sends `description` keyword + `category=GENERAL_ITEM`
- Both include any active filter parameters (district, sector, item_type, status)

---

### 4.2 Results Grid

**Purpose**: Display search results (or recent items before searching).

| Component | Details |
|---|---|
| **Section title** | "Recent Lost & Found Items" |
| **Count label** | "Showing {n} of {total} results." |
| **Grid** | `GridView` with `maxCrossAxisExtent: 270`, `childAspectRatio: 0.82` |
| **Each card** | Reference code header badge, item type icon, type name, district, sector, found date, "View Details" button |
| **Load More** button | Shows only when more items exist. Adds 8 more items per click |
| **Empty state** | "No items found. Try adjusting your search or filters." |
| **Before search** | Shows 8 dummy/recent items as preview |

---

### 4.3 Sidebar (Right Column)

**Purpose**: Supplementary content alongside results.

| Component | Type | Contents |
|---|---|---|
| **How It Works** | Card with 3 steps | Step 1: Search. Step 2: Submit claim with OTP. Step 3: Collect with verification |
| **FAQ** | Card with 3 questions | "How do I claim?", "What items can be claimed?", "How long are items held?" — each opens a dialog |

---

### 4.4 Security Banner (Footer)

| Component | Details |
|---|---|
| **Full-width teal banner** | "Secure & Easy Claim Process" heading |
| **Description** | Explains OTP verification process |
| **Lock icon** | Visual security indicator |

---

### 4.5 Case Details Dialog

**Purpose**: Detailed view of a found item before the citizen decides to claim it.

| Component | Details |
|---|---|
| **Reference code** | Shown with icon |
| **Item type + icon** | Visual category indicator |
| **Description** | Full description (masked for sensitive docs — no full document numbers) |
| **Location** | District + Sector where found |
| **Found date** | Date the item was found |
| **Status chip** | Current case status |
| **Photo** | If available, shows the item photo |
| **"Claim this Item"** button | Amber button → goes to Claim Submission flow |

---

### 4.6 Claim Submission Flow (Multi-Step Dialog)

**Step 1 — Claim Form**:

| Field | Type | Details |
|---|---|---|
| **Full Name** | `TextFormField` | Claimer's name |
| **Phone Number** | `TextFormField` | `+250...` format for OTP delivery |
| **Ownership Proof** | `TextFormField` (multi-line) | "Describe: color, brand, unique marks, contents" |
| **Submit & Send OTP** | `ElevatedButton` | Sends `POST /public/cases/{id}/claim` then `POST /public/otp/request` |

**Step 2 — OTP Verification**:

| Field | Type | Details |
|---|---|---|
| **Instruction text** | Text | "An OTP has been sent to your phone." |
| **OTP code input** | `TextFormField` | 6-digit code |
| **Verify OTP** button | `ElevatedButton` | Sends `POST /public/otp/verify` |
| **Debug OTP** button | `TextButton` (dev only) | Shows OTP for testing |

**Step 3 — Success / Pickup Instructions**:

| Component | Details |
|---|---|
| **Success icon** | Green checkmark |
| **Title** | "Claim Verified!" |
| **Body** | "Your claim has been verified. Please collect your item from:" |
| **Pickup point** | Name and address of collection office |
| **Note** | "Bring a valid ID and your reference code to the pickup point." |
| **Done button** | Closes dialog |

---

## 5. Key Differences: Staff Portal vs Admin/Supervisor Portal

| Aspect | Staff Portal | Admin/Supervisor Portal |
|---|---|---|
| **Purpose** | Operational — create cases, interact with items | Management — oversee, approve, analyze |
| **Case scope** | Cases in staff's district (should be filtered) | All cases system-wide |
| **Can create cases** | ✅ Yes — primary function | ❌ No create form (monitor only) |
| **Can approve claims** | ❌ No | ✅ Yes — especially for sensitive docs |
| **Can manage users** | ❌ No | ✅ Yes (ADMIN only) |
| **Registry** | Search + Add individual entries | View all + Bulk CSV import + Edit |
| **Inventory** | View own location stock | Full reconciliation across all locations |
| **Reports** | ❌ No reports section | ✅ Full analytics and charts |
| **Audit logs** | ❌ No | ✅ Full searchable audit trail |
| **Dashboard metrics** | 4 numbers (today's workload) | 9-status breakdown + district + inventory |
| **Case actions** | Notify, Verify, Resolve, Escalate | Approve/Reject claims |
| **Profile page** | ✅ Yes | ❌ No (shows name in AppBar/sidebar) |

---

## 6. Shared UI Components

| Component | Used In | Details |
|---|---|---|
| `StatusChip` | Admin, Staff | Colored badge showing case status. Colors map: UNMATCHED=grey, MATCHED=blue, NOTIFIED=amber, CLAIM_SUBMITTED=orange, VERIFIED=teal, READY_FOR_PICKUP=green, RESOLVED=green, ESCALATED=red, ARCHIVED=grey |
| `AppColors` | All portals | Primary `#1A6B8A`, Secondary `#27A69A`, Accent `#F5A623`, Background `#F5F9FB`, Surface white, Light Fill `#E8F4F8`, Text Primary `#1C2B36`, Text Secondary `#4A7A8A`, Error `#D32F2F`, Success `#388E3C` |
| Themed cards | Admin ([_adminCard](file:///d:/More_Projects/Projects/FindLostItems/application/app/lib/features/admin/admin_portal.dart#181-199)), Staff ([_staffCard](file:///d:/More_Projects/Projects/FindLostItems/application/app/lib/features/staff/staff_portal.dart#175-193)) | White rounded card with shadow, title + optional action + child content |
| Sidebar layout | Admin, Staff | 220px white sidebar with user card + nav list. Collapses to bottom nav on narrow |
| Navigation items | Admin, Staff | Icon + active icon + label + page widget |

---

## 7. Full Screen Inventory (All Portals)

| Portal | Screens | Count |
|---|---|---|
| **Login** | Login Screen | 1 |
| **Admin/Supervisor** | Dashboard, All Cases, Claims Review, Reports, Inventory, Users (admin), Registry, Audit Logs | 7-8 |
| **Staff** | Dashboard, Case List, Create Case, Registry Search, Add Registry, Inventory, Profile | 7 |
| **Public** | Landing/Search (with Results Grid), Case Details Dialog, Claim Form Dialog, OTP Dialog, Success Dialog | 5 (1 page + 4 dialogs) |
| **TOTAL** | | **20–21 screens/dialogs** |

---

## 8. Navigation Flow Diagram

```mermaid
graph TD
    A["App Start"] --> B{"/login"}
    B -->|"Admin/Supervisor JWT"| C["/admin"]
    B -->|"Staff JWT"| D["/staff"]
    B -->|"Public Portal button"| E["/public"]

    C --> C1["Dashboard"]
    C --> C2["All Cases"]
    C --> C3["Claims Review"]
    C --> C4["Reports"]
    C --> C5["Inventory"]
    C --> C6["Users (Admin only)"]
    C --> C7["Registry"]
    C --> C8["Audit Logs"]
    C3 -->|"Approve/Reject"| C3

    D --> D1["Dashboard"]
    D --> D2["Case List"]
    D --> D3["Create Case"]
    D --> D4["Registry Search"]
    D --> D5["Add Registry"]
    D --> D6["Inventory"]
    D --> D7["Profile"]
    D2 -->|"Tap case"| D2a["Case Detail Dialog"]
    D2a -->|"Notify/Verify/Resolve/Escalate"| D2a

    E --> E1["Search + Results Grid"]
    E1 -->|"View Details"| E2["Case Details Dialog"]
    E2 -->|"Claim this Item"| E3["Claim Form"]
    E3 -->|"Submit"| E4["OTP Verification"]
    E4 -->|"Verify"| E5["Success + Pickup Instructions"]
```

---

## 9. Summary of Gaps (What Still Needs Implementation)

### Critical Gaps

| # | Portal | Gap | Impact |
|---|---|---|---|
| 1 | Admin | No filters on All Cases (status, district, search) | Unusable with many cases |
| 2 | Admin | Claims Review has no claim detail view (proof answers, claimant info) | Can't make informed approve/reject decision |
| 3 | Admin | No CSV bulk import on Registry page | Core feature for populating People Registry |
| 4 | Admin | Reports are text-only — no charts | Poor visual analysis |
| 5 | Staff | Create Case has no photo upload | Can't document item appearance |
| 6 | Staff | District/Sector are text fields, not dropdowns | Inconsistent data entry |
| 7 | Staff | Dashboard shows all cases, not filtered to staff's district | Misleading numbers |
| 8 | Staff | Case Detail Dialog doesn't show matched person or claim info | Staff can't see full case context |
| 9 | Public | Claim flow works but needs better error handling | UX issues on failures |

### Nice-to-Have Gaps

| # | Portal | Gap |
|---|---|---|
| 10 | Admin | Export cases/reports to CSV/PDF |
| 11 | Admin | Audit log general search (not just by case ID) |
| 12 | Staff | Change password on Profile page |
| 13 | Staff | Quick action buttons on dashboard |
| 14 | Public | Claim status tracking page (enter reference code to check claim status) |
| 15 | All | Real-time notifications / badge counts on nav items |
