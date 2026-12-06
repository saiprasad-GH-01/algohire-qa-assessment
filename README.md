# AlgoHire QA Engineering Assessment — Shady Meadows B&B & Restful Booker

End-to-end Quality Assurance portfolio covering **Manual & Exploratory Testing**, **REST API Automation (Postman)**, **PostgreSQL Data Integrity Audits**, **Playwright UI/API Automation**, and **Defect Reporting** for `automationintesting.online` and `restful-booker.herokuapp.com`.

## Repository Layout

```text
├── api/
│   └── collection.json        # Postman v2.1 collection (15 requests, 38 passing assertions)
├── evidence/                  # 18 screenshots of SQL, Postman, UI exploratory bugs & Playwright run
├── report/
│   ├── report.md              # Full QA assessment & bug report (Markdown)
│   └── report.pdf             # Final compiled QA report (PDF)
├── sql/
│   └── queries.sql            # PostgreSQL 16 validation & anomaly audit queries
├── test-cases/                # Structured functional, boundary & negative test cases
├── tests/
│   └── booking.spec.ts        # Playwright TypeScript automated smoke & API contract suite (3/3 pass)
├── package.json
└── .gitignore

Quick Start — Running Automated Tests
1. Playwright Suite (UI + API)

npm install
npx playwright install chromium
npx playwright test --reporter=list

2. Postman API Collection
Import api/collection.json into Postman.

Under Collection Variables, set username = admin and password = password123 in Current Value.

Run the collection via Collection Runner (38/38 assertions pass).

3. SQL Audit Queries
Run sql/queries.sql in any PostgreSQL 16 environment (verified on db-fiddle.com).

Key Findings Summary
UI: Past-date room search allowed; cross-page Single room price discrepancy (£100 vs £99 + unannounced £25 cleaning fee); intermittent broken room image & duplicate header; duplicate Room 101 permitted in /admin/rooms.

API: Reversed booking dates (checkout < checkin) accepted with 200 OK; missing Accept header returns undocumented 418 I'm a Teapot; DELETE /booking/:id and GET /ping return 201 Created.

SQL: Detected double-booked room intervals, duplicate payment entries inflating revenue, and duplicate room numbers.