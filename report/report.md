# AlgoHire QA Engineering Assessment — Comprehensive Test & Audit Report

**Candidate:** Sai Prasad Bommakanti  
**Submission Date:** December 6, 2026  
**Systems Under Test:**
* **Web Application (UI & Admin):** `https://automationintesting.online` (Shady Meadows B&B / Restful Booker Platform)
* **REST API:** `https://restful-booker.herokuapp.com` (`/apidoc/index.html`)
* **Database Audit Environment:** PostgreSQL 16 (`db-fiddle.com`)

---

## 1. Executive Summary & Coverage Overview

An end-to-end quality assurance audit was executed across the database, REST API, public booking storefront, and administrative portal layers.

| Layer / Scope | Artifacts | Execution Summary | Key Defects & Anomalies Identified |
| :--- | :--- | :--- | :--- |
| **Database & SQL Audit** | `sql/queries.sql` | 4 core validation queries + 3 integrity audit queries executed on PostgreSQL 16 | Duplicate room numbers (`101`), overlapping double bookings, duplicate payment rows inflating revenue, negative/zero-night stay ranges |
| **REST API Testing** | `api/collection.json` | 15 requests / **38 assertions passed (0 failed)** in Postman Collection Runner (248 ms avg response) | Missing `Accept` header returns HTTP `418 I'm a Teapot`; reversed dates (`checkout < checkin`) accepted with `200 OK`; missing field-level validation |
| **Functional & Exploratory UI** | `test-cases/`, `evidence/` | 3 exploratory charters + negative/boundary & admin sync verification | Past-date availability accepted; cross-page room price mismatch (£100 vs £99); intermittent broken room image & duplicate header; duplicate Room `101` in Admin; generic validation banner |
| **UI & API Automation (Bonus)** | `tests/booking.spec.ts` | **3/3 Playwright tests passed** (`npx playwright test`) | Automated smoke verification of storefront booking entry, contact form blank validation, and API `POST`/`GET` contract |

---

## 2. Defect & Documentation Mismatch Log

### A. UI & Storefront Defects
1. **BUG-UI-001 (High): Past Dates Accepted in Room Availability Search**
   * **Evidence:** `evidence/ui-past-dates-availability.png`
   * **Details:** Entering past dates (`03/12/2026` to `04/12/2026` on `05/12/2026`) in *Check Availability & Book Your Stay* does not block past check-ins and displays Single, Double, and Suite rooms with active *Book now* buttons.
2. **BUG-UI-002 (High): Cross-Page Pricing Discrepancy & Unannounced Cleaning Fee**
   * **Evidence:** `evidence/ui-past-dates-availability.png`, `evidence/ui-booking-success.png`
   * **Details:** Single room is advertised at **£100/night** on the home page, renders at **£99/night** on initial single-room navigation, and adds an unannounced **£25 Cleaning fee** in the booking summary that is absent from the REST API `totalprice` schema.
3. **BUG-UI-003 (Medium): Intermittent Broken Room Image & Duplicate Header Bar**
   * **Evidence:** `evidence/broken-ui-image.png`, `evidence/UI-backward-navigationfail.png`
   * **Details:** Navigating directly to the Single room page intermittently renders a broken `Room Image` asset icon, placeholder description text (`"Please enter a description for this room"`), and a duplicated `Shady Meadows B&B` navigation bar above the calendar widget.
4. **BUG-UI-004 (Medium): Duplicate Room Number (`101`) Allowed in Admin Master Data**
   * **Evidence:** `evidence/ui-admin-duplicate-room.png`
   * **Details:** `/admin/rooms` permits multiple active rooms sharing Room `#101` (`101 | Single | true | 100` and `101 | Single | false | 100`), creating front-desk allocation ambiguity.
5. **BUG-UI-005 (Low): Non-Specific Validation Banner on Booking Form**
   * **Details:** Submitting a 1-character Lastname returns `• size must be between 3 and 30` without identifying which input field failed validation.

### B. REST API & Documentation Mismatches (`restful-booker.herokuapp.com`)
1. **BUG-API-001 (High): Reversed Check-In/Check-Out Dates Accepted (`200 OK`)**
   * **Evidence:** `evidence/api-bug-reversed-dates.png`
   * **Details:** `POST /booking` accepts `checkin: "2026-12-20"` and `checkout: "2026-12-15"` (`checkout < checkin`), creating a negative-duration booking instead of returning `400 Bad Request`.
2. **BUG-API-002 (Medium): Undocumented `418 I'm a Teapot` Status on Missing `Accept` Header**
   * **Evidence:** `evidence/api-doc-mismatch-418.png`
   * **Details:** Omitting `Accept: application/json` on `GET /booking/:id` returns HTTP `418 I'm a Teapot` rather than standard `406 Not Acceptable` or default JSON, which is undocumented in `/apidoc/index.html`.
3. **BUG-API-003 (Medium): Documentation vs. Live Behavior Mismatches**
   * `GET /ping` returns `201 Created` instead of standard `200 OK`.
   * `DELETE /booking/:id` returns `201 Created` upon deletion rather than `200 OK` or `204 No Content`.
   * `POST /auth` with invalid credentials returns `200 OK` with `{"reason": "Bad credentials"}` instead of HTTP `401 Unauthorized`.

### C. Database Integrity Audit Findings (`sql/queries.sql`)
* **Evidence:** `evidence/sql-required-queries-1.png` through `4.png`, `evidence/sql-audit-double-booking.png`, `evidence/sql-audit-duplicate-payment.png`
* **Findings:** Identified overlapping date reservations on identical rooms (missing `EXCLUDE USING gist` constraint), duplicate `room_number` entries (`101`), multiple `PAID` payment records per booking inflating net revenue totals, and invalid `checkout <= checkin` rows.

---

## 3. Repository Structure & Verification Evidence

* `test-cases/` — Structured manual test suite covering UI storefront, booking flows, admin portal, and negative/boundary conditions.
* `api/collection.json` — Postman v2.1 collection with automated assertions and dynamic variable chaining (`{{token}}`, `{{bookingId}}`).
* `sql/queries.sql` — PostgreSQL 16 business reporting queries and data-integrity audit checks.
* `tests/booking.spec.ts` — Playwright TypeScript automated test suite (`3/3 passing`).
* `evidence/` — 18 timestamped screenshots covering SQL execution, Postman runner results, live UI exploratory defects, Admin sync, and Playwright CLI pass output.