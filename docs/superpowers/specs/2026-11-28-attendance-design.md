# Employee attendance

Extend the existing Flutter / Spring Boot / PostgreSQL application. The user authorized implementation after confirming that late, half-day leave and full-day leave each consume one bonus-leave day, capped at one count per date. Permission breaks within the daily allowance are excused.

Employee login uses organization code, phone and an admin-assigned six-digit PIN (hashed). Admin email/password login remains available. Employees have full-time/part-time classification and an attendance start date. Only employees appear on the presence board.

Employee screen: app bar, large single round IN/OUT action, organization presence list with weekly leave highlighting, own annual allowance used/limit. Refresh periodically and after each punch; mutations use server time in Asia/Kolkata and reject stale expected states.

Admin screens: employee creation and PIN reset; weekday/Sunday settings; dated attendance history and corrections with required reason and audit history. Settings are effective-dated so changing future schedules does not rewrite prior dates.

Defaults (implementation decisions): Monday-Saturday working, Sunday optional with its own schedule; week begins Monday; calendar-year allowance 48; weekday shift 09:00-18:00, Sunday 09:00-13:00; lunch window 12:30-15:00 (Sunday 11:00-12:30), duration 60 (Sunday 30) minutes; permission 60 (Sunday 30) minutes. Admin may change all these values. Same schedule applies to both employment types until configured otherwise in a future feature.

Attendance rules: timestamps alternate IN/OUT. One break starting inside the lunch window is lunch; return must fit the window and duration, excess consumes permission. Other paired breaks consume permission. Early arrivals and late departures are allowed. Late first arrival and early final departure count as one bonus day; short intermediate permission outings do not. A lunch exit with no return becomes half-day leave when the shift ends. No attendance after shift end is full-day leave. Missing final OUT is flagged after the date ends. An active day's unreturned break remains provisional until shift end. Red names indicate half/full leave during the current configured week, not lateness alone. Nonworking dates never consume allowance. Count from employee start date, never before employment, and do not clamp actual usage to the limit.

Corrections replace a date's ordered punches and optionally mark PRESENT/HALF_DAY/FULL_DAY/AUTO. PRESENT explicitly excuses that date for bonus purposes. Future dates/times, unordered punches, cross-organization edits and invalid schedules are rejected. Audit records retain actor, reason and before/after values. Attendance remains a same-calendar-day system; overnight shifts are rejected.

Approach: extend existing backend as the authoritative calculator and existing Flutter UI. Device-only storage would not share presence across employees; replacing the backend would duplicate working authentication and organization boundaries.

Validation: pure rule tests for boundaries, lunch, permission, Sunday and daily cap; API integration tests for organization isolation, authentication, correction audit and stale punches; Flutter widget tests for employee actions, errors, presence and allowance; analyze and build.
