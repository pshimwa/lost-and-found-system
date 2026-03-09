Lost & Found System – Rwanda
System Requirements Document (SRD)

I want to build a Lost and Found system in Rwanda that works on both a website and a mobile application. Since there is no official government API to verify national IDs or passports, the system should mimic how such a system would work by using an internal database table called “People Registry.” This table will contain document number (such as National ID or passport number), full name, phone number, and optionally email address. When a staff member records a found document like a National ID, the system should automatically check this People Registry table to see if the document number exists. If it exists, the system should retrieve the name and phone number linked to that ID and mark the case as “Matched.” Then, the system should automatically send a voice message to that phone number informing the owner that their ID has been found in a specific district or sector and instruct them where to pick it up. The system should log that the notification was sent and update the case status to “Notified.”
When the person comes to collect the document, the staff member should verify their identity, either by sending a one-time password (OTP) to their phone or by manual identity verification. Once verification is successful and the document is handed over, the staff member should mark the case as “Resolved” or “Returned.” The system must record who handled the release and when, so there is a full audit trail.
For more sensitive documents such as passports, driving licenses, bank cards, or student cards, the system should include stricter control. These items should be tracked like inventory, similar to an Excel stock table. When such a document is found, it should be recorded as an “IN” entry in an inventory ledger. When it is returned to the owner, it should be recorded as an “OUT” entry. This allows the system to compare what is currently in storage versus what has been returned, ensuring accountability. In addition to voice notification, the system should also send an email to the registered email address if available, informing the owner that the document has been found and providing pickup instructions. Before releasing these sensitive documents, the system should require stronger verification and possibly supervisor approval.
For general items such as wallets, bags, glasses, keys, or phones, the process should be different because there is usually no document number to match. In this case, the staff member will create a case with detailed description and optionally upload a photo. The owner will search the public portal and submit a claim. To verify ownership, the system should ask the claimant to describe specific details of the item (for example color, brand, unique marks, or contents inside the wallet). If the answers match what the staff recorded, the staff can approve the claim and mark the case as resolved. These items can also be tracked in the inventory ledger if needed.
The system must support different case statuses such as Unmatched, Matched, Notified, Claim Submitted, Verified, and Resolved. It should allow staff to filter cases by district, sector, and item type. The public portal should allow users to search using document number or reference code and submit a claim with OTP verification. The system should also include proper role-based access control so that sensitive information like full document numbers or document images is not publicly visible. All actions taken in the system should be recorded in an audit log for accountability.
The goal of this system is to simulate how a real government-integrated lost and found system would work, even without access to official APIs, while ensuring security, accountability, and proper tracking of both sensitive documents and general items.

Purpose:
This document defines the system requirements for a web and mobile Lost & Found system designed for Rwanda. The system records found items, matches sensitive documents using a mock People Registry, notifies owners, verifies claims, and tracks cases until resolved.
1. Platforms
- Web Admin (Staff and Supervisors)
- Mobile App (Staff use)
- Public Web Portal (Owner search and claim)
2. User Roles
Staff: Create cases, trigger notifications, verify, and resolve cases.
Supervisor/Admin: Manage users, approve sensitive releases, view reports.
Owner/Public: Search for items, submit claim, verify via OTP.
3. Item Categories
Sensitive Documents: National ID, Passport, Driving License, Bank Card, Student Card.
General Items: Wallet, Bag, Glasses, Keys, Phone, Others.
4. Workflow Overview
Step 1: Staff records found item.
Step 2: System checks People Registry for matching document number.
Step 3: System sends notification (/SMS/Email).
Step 4: Owner submits claim and verifies identity (OTP/manual).
Step 5: Staff marks case as Resolved after successful pickup.
5. Case Status Values
- UNMATCHED
- MATCHED
- NOTIFIED
- CLAIM_SUBMITTED
- VERIFIED
- READY_FOR_PICKUP
- RESOLVED
- ESCALATED
- ARCHIVED
6. Core Database Tables
People Registry Table:
Fields: document_number, document_type, full_name, phone, email, timestamps.
Found Cases Table:
Fields: reference_code, category, item_type, document_number, description, found_location, pickup_point, status, matched_person_id, timestamps.
Claims Table:
Fields: case_id, claimer_name, claimer_phone, proof_answers, otp_verified, status.
Notifications Table:
Fields: case_id, channel (VOICE/SMS/EMAIL), recipient, message, status, timestamps.
Audit Log Table:
Fields: user_id, case_id, action, details, timestamp.
Inventory Ledger Table:
Fields: case_id, movement_type (IN/OUT), handled_by, timestamp.
7. Required API Endpoints
- POST /auth/login
- POST /cases
- GET /cases
- GET /cases/{id}
- POST /cases/{id}/notify
- POST /cases/{id}/verify
- POST /cases/{id}/resolve
- GET /public/cases/search
- POST /public/cases/{id}/claim
- POST /public/otp/request
- POST /public/otp/verify
8. Security Requirements
- Role-based access control.
- Mask sensitive document numbers.
- Audit trail for all actions.
- OTP verification for sensitive releases.
- Secure file storage for document images.
9. Reporting Requirements
- Cases by district and sector.
- Cases by item type.
- Resolution time analytics.
- Inventory reconciliation report.
10. Development Phases
Phase 1 (MVP): Core case workflow, registry matching, notifications (mock), claim portal.
Phase 2: Real SMS/Voice integration, advanced analytics dashboard, multilingual support.
