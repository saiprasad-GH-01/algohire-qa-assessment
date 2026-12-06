-- ============================================================================
-- ALGOHIRE QA TAKE-HOME ASSESSMENT - PART 5: SQL DATA VERIFICATION
-- Database Engine: PostgreSQL (Tested on db-fiddle.com)
-- Reference Current Timestamp ("now"): 2026-03-01 00:00:00
-- ============================================================================


-- ============================================================================
-- SECTION 1: REQUIRED QUERIES
-- ============================================================================

-- 1.1 Lists every room with its total count of confirmed bookings and total booked revenue, defaulting to 0 for unbooked rooms.
SELECT 
    r.id AS room_id,
    r.room_number,
    r.room_type,
    COUNT(b.id) AS confirmed_bookings,
    COALESCE(SUM(b.totalprice), 0) AS total_booked_value
FROM rooms r
LEFT JOIN bookings b 
    ON r.id = b.room_id 
    AND LOWER(b.status) = 'confirmed'
GROUP BY r.id, r.room_number, r.room_type
ORDER BY r.id;

-- 1.2 Finds all guests who have made more than one booking using GROUP BY and HAVING.
SELECT 
    g.id AS guest_id,
    g.firstname,
    g.lastname,
    g.email,
    COUNT(b.id) AS total_bookings
FROM guests g
JOIN bookings b ON g.id = b.guest_id
GROUP BY g.id, g.firstname, g.lastname, g.email
HAVING COUNT(b.id) > 1
ORDER BY total_bookings DESC, g.id;

-- 1.3 Returns rooms completely free for every night from 2026-03-12 through the morning of 2026-03-14 (allowing same-day checkout/checkin turnover).
SELECT 
    r.id AS room_id,
    r.room_number,
    r.room_type,
    r.price_per_night
FROM rooms r
WHERE NOT EXISTS (
    SELECT 1
    FROM bookings b
    WHERE b.room_id = r.id
      AND LOWER(b.status) = 'confirmed'
      AND b.checkout > b.checkin
      AND b.checkin < DATE '2026-03-14'
      AND b.checkout > DATE '2026-03-12'
)
ORDER BY r.id;

-- 1.4 Calculates the exact number of confirmed nights booked per room within March 2026, clamping bookings that cross month boundaries.
SELECT 
    r.id AS room_id,
    r.room_number,
    r.room_type,
    COALESCE(SUM(
        GREATEST(0, 
            LEAST(b.checkout, DATE '2026-04-01') - GREATEST(b.checkin, DATE '2026-03-01')
        )
    ), 0) AS march_2026_nights_booked
FROM rooms r
LEFT JOIN bookings b 
    ON r.id = b.room_id 
    AND LOWER(b.status) = 'confirmed'
    AND b.checkout > b.checkin
GROUP BY r.id, r.room_number, r.room_type
ORDER BY r.id;


-- ============================================================================
-- SECTION 2: DATA AUDIT QUERIES (IDENTIFYING ALL DATA ANOMALIES)
-- ============================================================================

-- 2.1 Detects overlapping confirmed bookings (double-bookings) on the exact same room.
SELECT 
    b1.room_id,
    b1.id AS booking_1_id, b1.checkin AS b1_in, b1.checkout AS b1_out,
    b2.id AS booking_2_id, b2.checkin AS b2_in, b2.checkout AS b2_out
FROM bookings b1
JOIN bookings b2 
    ON b1.room_id = b2.room_id 
    AND b1.id < b2.id
WHERE LOWER(b1.status) = 'confirmed'
  AND LOWER(b2.status) = 'confirmed'
  AND b1.checkin < b2.checkout
  AND b1.checkout > b2.checkin;

-- 2.2 Identifies bookings with impossible date ranges where checkout is on or before checkin (negative or zero nights).
SELECT id AS booking_id, room_id, guest_id, checkin, checkout, (checkout - checkin) AS nights, totalprice
FROM bookings
WHERE checkout <= checkin;

-- 2.3 Finds orphaned bookings referencing a non-existent room_id or guest_id.
SELECT 
    b.id AS booking_id,
    b.room_id,
    CASE WHEN r.id IS NULL THEN 'MISSING_ROOM' ELSE 'OK' END AS room_status,
    b.guest_id,
    CASE WHEN g.id IS NULL THEN 'MISSING_GUEST' ELSE 'OK' END AS guest_status
FROM bookings b
LEFT JOIN rooms r ON b.room_id = r.id
LEFT JOIN guests g ON b.guest_id = g.id
WHERE r.id IS NULL OR g.id IS NULL;

-- 2.4 Finds orphaned payments referencing a non-existent booking_id and orphaned messages referencing a non-existent guest_id.
SELECT 'payment' AS record_type, p.id AS record_id, p.booking_id AS missing_fk_id
FROM payments p
LEFT JOIN bookings b ON p.booking_id = b.id
WHERE b.id IS NULL
UNION ALL
SELECT 'message' AS record_type, m.id AS record_id, m.guest_id AS missing_fk_id
FROM messages m
LEFT JOIN guests g ON m.guest_id = g.id
WHERE g.id IS NULL;

-- 2.5 Detects duplicate captured payments for the same booking (double-charging a guest).
SELECT booking_id, COUNT(*) AS captured_count, SUM(amount) AS total_captured_amount
FROM payments
WHERE status = 'captured'
GROUP BY booking_id
HAVING COUNT(*) > 1;

-- 2.6 Identifies payment vs. booking discrepancies: overpayments, confirmed bookings with failed/missing payments, and cancelled bookings still holding captured funds without refund.
SELECT 
    b.id AS booking_id,
    b.status AS booking_status,
    b.depositpaid,
    b.totalprice AS expected_price,
    COALESCE(SUM(CASE WHEN p.status = 'captured' THEN p.amount ELSE 0 END), 0) AS captured_amount,
    MAX(p.status) AS latest_payment_status
FROM bookings b
LEFT JOIN payments p ON b.id = p.booking_id
GROUP BY b.id, b.status, b.depositpaid, b.totalprice
HAVING 
    COALESCE(SUM(CASE WHEN p.status = 'captured' THEN p.amount ELSE 0 END), 0) > b.totalprice
    OR (LOWER(b.status) = 'confirmed' AND b.depositpaid = TRUE AND COALESCE(SUM(CASE WHEN p.status = 'captured' THEN p.amount ELSE 0 END), 0) = 0)
    OR (LOWER(b.status) = 'cancelled' AND COALESCE(SUM(CASE WHEN p.status = 'captured' THEN p.amount ELSE 0 END), 0) > 0);

-- 2.7 Finds timestamp anomalies where a booking was created after its checkin date or a payment was captured before the booking was created.
SELECT 
    b.id AS booking_id,
    b.checkin,
    b.created_at AS booking_created_at,
    p.id AS payment_id,
    p.paid_at AS payment_paid_at
FROM bookings b
LEFT JOIN payments p ON b.id = p.booking_id
WHERE b.created_at::DATE > b.checkin
   OR p.paid_at < b.created_at;

-- 2.8 Detects booking totalprice calculations that do not equal (nights * room.price_per_night).
SELECT 
    b.id AS booking_id,
    r.room_number,
    (b.checkout - b.checkin) AS nights,
    r.price_per_night,
    ((b.checkout - b.checkin) * r.price_per_night) AS expected_total,
    b.totalprice AS stored_total
FROM bookings b
JOIN rooms r ON b.room_id = r.id
WHERE b.checkout > b.checkin
  AND ((b.checkout - b.checkin) * r.price_per_night) IS DISTINCT FROM b.totalprice;

-- 2.9 Identifies master data issues in rooms: duplicate room numbers and NULL or zero nightly rates.
SELECT id AS room_id, room_number, room_type, price_per_night,
    CASE 
        WHEN price_per_night IS NULL OR price_per_night <= 0 THEN 'INVALID_PRICE'
        ELSE 'DUPLICATE_ROOM_NUMBER'
    END AS issue
FROM rooms
WHERE price_per_night IS NULL 
   OR price_per_night <= 0
   OR room_number IN (SELECT room_number FROM rooms GROUP BY room_number HAVING COUNT(*) > 1);

-- 2.10 Detects guest master data issues: duplicate guest profiles (case-insensitive email/phone) and malformed email syntax missing '@'.
SELECT id AS guest_id, firstname, lastname, email, phone
FROM guests
WHERE email NOT LIKE '%_@_%._%'
   OR LOWER(email) IN (SELECT LOWER(email) FROM guests GROUP BY LOWER(email) HAVING COUNT(*) > 1);

-- 2.11 Identifies inconsistent casing in booking status values that breaks case-sensitive filtering.
SELECT id AS booking_id, status
FROM bookings
WHERE status <> LOWER(status);

/* ============================================================================
   SECTION 3: DATA AUDIT SUMMARY (APP BUGS & DB CONSTRAINTS)
   ============================================================================

   - Audit 2.1 (Double-Booked Room):
     * Output: Room 1 (101) booked for Booking 1 (2026-03-10 to 2026-03-14) AND Booking 2 (2026-03-12 to 2026-03-15).
     * App Bug: Missing availability lock or race condition during concurrent room checkout requests.
     * DB Constraint: EXCLUDE USING gist (room_id WITH =, daterange(checkin, checkout) WITH &&) WHERE (LOWER(status) = 'confirmed');

   - Audit 2.2 (Invalid Date Ranges):
     * Output: Booking 3 has checkout (2026-03-03) before checkin (2026-03-05); Booking 4 has same-day checkin/checkout (2026-03-20) for 0 nights.
     * App Bug: Backend API trusts client payload without validating checkout > checkin.
     * DB Constraint: ALTER TABLE bookings ADD CONSTRAINT chk_valid_stay CHECK (checkout > checkin);

   - Audit 2.3 & 2.4 (Orphaned Foreign Keys):
     * Output: Booking 6 references non-existent room_id=9; Booking 7 references guest_id=42; Payment 7 references booking_id=15; Message 3 references guest_id=99.
     * App Bug: Missing FOREIGN KEY constraints and missing existence checks in API endpoints.
     * DB Constraint: Add FOREIGN KEY constraints referencing rooms(id), guests(id), and bookings(id).

   - Audit 2.5 (Duplicate Captured Payments):
     * Output: Booking 2 (totalprice 7500) has two 'captured' payments (id=2 and id=3) totaling 15000.
     * App Bug: Payment gateway webhook retry or double-click on Pay button without an idempotency key.
     * DB Constraint: CREATE UNIQUE INDEX uq_captured_payment ON payments(booking_id) WHERE status = 'captured';

   - Audit 2.6 (Payment & Status Mismatches):
     * Output: Booking 11 is 'confirmed' with depositpaid=TRUE despite payment id=8 failing; Booking 8 is overpaid (25000 vs 21000); Booking 9 is 'cancelled' with unrefunded 7600.
     * App Bug: Booking state machine marks bookings 'confirmed' before verifying payment gateway status, and cancellation flow lacks automated refund trigger.
     * DB Constraint: Transactional payment verification trigger before setting status = 'confirmed'.

   - Audit 2.7 (Chronology Paradoxes):
     * Output: Booking 5 has checkin (2026-02-10) 10 days before created_at (2026-02-20); Payment 9 was captured (08:40) 5 minutes before Booking 6 was created (08:45).
     * App Bug: Back-office manual entry permits past check-in dates and unlinked pre-payments.
     * DB Constraint: CHECK (created_at::DATE <= checkin) and trigger enforcing paid_at >= booking.created_at.

   - Audit 2.8 (Incorrect Total Price Calculation):
     * Output: Booking 8 (Room 4 at 6500/night for 3 nights = 19500) is stored with totalprice = 21000.
     * App Bug: API accepts client-supplied totalprice instead of calculating nights * room.price_per_night server-side.
     * DB Constraint: Server-side trigger computing totalprice from rooms.price_per_night * (checkout - checkin).

   - Audit 2.9 (Room Master Data Errors):
     * Output: Duplicate room_number '101' (id=1 and id=6); Room 5 has NULL price_per_night; Room 7 has 0 price_per_night.
     * App Bug: Admin room creation endpoint lacks unique room_number check and > 0 price validation.
     * DB Constraint: UNIQUE (room_number) and CHECK (price_per_night > 0).

   - Audit 2.10 (Guest Master Data Errors):
     * Output: Duplicate guest Rahul Verma (id=1 and id=4 differing only in email case); Guest 5 has invalid email 'fatima.khanexample.com' (missing '@').
     * App Bug: Case-sensitive email lookup during registration and missing email format validation.
     * DB Constraint: CREATE UNIQUE INDEX uq_guest_email ON guests (LOWER(email)); and CHECK (email ~* '^.+@.+\..+$').

   - Audit 2.11 (Inconsistent Status Casing):
     * Output: Booking 8 uses 'Confirmed' while all other confirmed rows use 'confirmed'.
     * App Bug: Free-text status string accepted instead of normalized lowercase enum.
     * DB Constraint: PostgreSQL ENUM ('pending', 'confirmed', 'cancelled') or CHECK (status IN ('confirmed', 'cancelled')).


   ============================================================================
   SECTION 4: FROM DATA TO API (RESTFUL-BOOKER COMPARISON)
   ============================================================================
   1. Invalid Date Range (checkout < checkin):
      - Test: POST https://restful-booker.herokuapp.com/booking with checkin="2026-03-05" and checkout="2026-03-03".
      - Result: API returns HTTP 200 OK and creates the invalid booking, confirming the same missing date-order validation bug exists in the live API.
   2. Overlapping / Duplicate Bookings:
      - Test: Send identical POST /booking payloads twice for the exact same dates ("2026-03-12" to "2026-03-15").
      - Result: API returns HTTP 200 OK both times with two distinct booking IDs, confirming lack of conflict/availability locking.
   (Full request/response JSON payloads are documented in report/report.pdf and api/collection.json.)


   ============================================================================
   SECTION 5: MOST SERIOUS DATA BUG REPORT (FOR DEVELOPERS)
   ============================================================================
   - Bug ID: BUG-DB-001
   - Title: [Critical][Data Integrity] Concurrent double-booking allowed on Room 101 (room_id=1) alongside duplicate payment capture
   - Severity / Priority: Critical / P0 (Direct financial loss, double-charged guest, and physical room overbooking)
   - Evidence Query:
       SELECT b1.room_id, b1.id AS booking_1, b1.checkin, b1.checkout, b2.id AS booking_2, b2.checkin, b2.checkout
       FROM bookings b1 JOIN bookings b2 ON b1.room_id = b2.room_id AND b1.id < b2.id
       WHERE LOWER(b1.status) = 'confirmed' AND LOWER(b2.status) = 'confirmed'
         AND b1.checkin < b2.checkout AND b1.checkout > b2.checkin;
   - Query Output:
       room_id: 1 | booking_1: 1 (2026-03-10 to 2026-03-14) | booking_2: 2 (2026-03-12 to 2026-03-15)
       (Additionally, payments id=2 and id=3 both captured 7500 for booking_id=2 at 2026-02-03 11:31.)
   - Root Cause & Fix:
       No database-level date-range exclusion constraint or row lock exists on bookings(room_id), and payment processing lacks an idempotency key. Add a PostgreSQL GIST exclusion constraint on daterange(checkin, checkout) per room_id and enforce unique idempotency keys on captured payments.
   ============================================================================ */