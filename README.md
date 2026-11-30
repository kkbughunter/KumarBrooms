# Kumar Brooms attendance

Flutter employee/admin app with a Spring Boot API and PostgreSQL persistence.

[Employee screen preview](docs/attendance-preview.png) (sample data).

## Run locally

1. Create a PostgreSQL database named `kumarbrooms` (or supply a different JDBC URL).
2. Set database credentials and start the backend (Java 21):

```powershell
cd backend
$env:SPRING_DATASOURCE_URL = 'jdbc:postgresql://localhost:5432/kumarbrooms'
$env:SPRING_DATASOURCE_USERNAME = 'postgres'
$env:SPRING_DATASOURCE_PASSWORD = '<your database password>'
.\gradlew.bat bootRun
```

3. Start Flutter with the matching API URL:

```powershell
cd kumarbrooms
flutter pub get
# Browser on the same computer:
flutter run -d chrome --dart-define=API_BASE_URL=http://localhost:8080
# Android emulator:
flutter run --dart-define=API_BASE_URL=http://10.0.2.2:8080
```

For a physical phone, use the computer's LAN IP instead of localhost. The API URL is a build-time setting. The repository's existing default API hostname remains unchanged; use `API_BASE_URL` for local development.

Create an organization from the login screen to obtain the first administrator. Both admins and employees sign in with **phone number and six-digit PIN**, without an organization code. The role is detected automatically. Create employees under **Setup → Manage employees**. Leading zeros are preserved. PINs are hashed, and five failed attempts lock the account for 15 minutes. An admin PIN reset clears the lock and immediately revokes the employee's old access and refresh tokens.

Existing admins use **Existing admin? Set up PIN** once, verifying their old email/password and choosing a unique phone and PIN. The organization and attendance data stay intact.

## Upgrade and remembered sessions

Phone numbers must now be unique across all accounts. Before upgrading a database with multiple organizations, check for duplicates:

```sql
SELECT login_phone, COUNT(*) FROM users
WHERE login_phone IS NOT NULL GROUP BY login_phone HAVING COUNT(*) > 1;
```

Resolve duplicates by assigning each account its own verified number (keep `user_details.phone` consistent with `users.login_phone`). Startup deliberately fails if duplicates remain, then creates a database unique index to prevent concurrent duplicate registrations. Schema additions for annual opening balances, leave requests and session versions use the existing Hibernate schema-update configuration. Back up the database before upgrading.

The device remembers session cookies and user identity, not the plaintext PIN. Access tokens renew automatically after their 15-minute expiry, including when multiple requests expire together. Refresh sessions last a rolling 365 days. Temporary network failures retain the local identity and offer retry. Explicit logout removes the local identity and native device cookies even offline; web HttpOnly cookies are cleared when the server receives logout. A revoked session, changed PIN, cleared device storage or more than a year of inactivity requires signing in again.

## What is included

- Full-time / part-time employee creation and PIN reset.
- Single round employee Check In/Out button; timestamped punches use server time in Asia/Kolkata.
- Shared presence list refreshed every 15 seconds, on resume and after punches.
- Personal calendar-year bonus-leave usage; at most one count per date. Late arrival, half-day leave and full-day leave each count one. Actual usage can exceed the allowance and remains visible.
- Working-day selection, week start, yearly allowance, and separate weekday/Sunday shifts, lunch windows, lunch duration and permission allowance.
- Employee history, dated corrections, leave overrides and an audit trail with actor, reason, old values and new values.
- Admin bottom navigation: **Home** (today's team and available leave), **Log** (date arrows and each employee's punches), **Report** (Monday–Sunday late/full/half counts, waiver and annual totals), **Setup** (employees, schedules, opening counts).
- Opening counts are stored per employee and calendar year, added to attendance recorded since the employee's start date. Editing replaces the opening value and records an audit reason; it does not rewrite attendance. Use only usage from before tracking began to avoid double-counting.
- Employee full-day/half-day leave requests for today or the next year. Admins approve/reject from Home → Leave requests. Pending and rejected requests do not change attendance. Approval preserves punches, records an override and audit entry, and future leave counts only when its date arrives. Nonworking dates and duplicate pending/approved requests are rejected.
- IN employees appear first on both boards. Only the IN badge is green. Names and full cards turn red for an unwaived late/leave day this week. The employee screen includes **Team week status**.
- Dates display as `DD-MM-YYYY`; time displays as `hh:mm:ss AM/PM` in IST, including audit timestamps. API date/time fields remain ISO formatted.
- Organization-scoped APIs; stale/replayed punches rejected using business date, state and revision. Corrections advance the same revision.

## Rule details and defaults

Monday–Saturday are working days by default; Sunday can be enabled. Week starts Monday. Annual allowance defaults to 48. Full-time and part-time are classifications and currently share the organization's schedule.

| Rule | Monday–Saturday | Sunday |
|---|---|---|
| Shift | 09:00–18:00 | 09:00–13:00 |
| Lunch window | 12:30–15:00 | 11:00–12:30 |
| Lunch duration | 60 minutes | 30 minutes |
| Permission allowance | 60 minutes | 30 minutes |

All values above are editable. Schedule changes take effect today or a future date and preserve earlier dates' rules. Saved future schedules are listed under settings; use one as a template and select its effective date to edit it.

Early arrivals and late departures are allowed. Late first arrival and early final departure incur one bonus-leave count. Intermediate outings within the permission allowance are excused. The first outing starting in the lunch window is lunch; time exceeding the lunch duration or window uses permission. Further outings use permission. A lunch exit with no return becomes half-day leave at shift end. No punches after shift end becomes full-day leave. Missing final checkout is flagged when the calendar date ends. No absence is counted before the employee's creation date or on nonworking dates.

Names and full cards turn light red after a late, half-day or full-day leave incident, through Sunday, while any such incident remains unwaived. Reporting weeks are always Monday–Sunday. Corrections recalculate totals and highlighting. `PRESENT` explicitly excuses the bonus deduction; `AUTO` calculates it from punches. Presence itself always comes from IN/OUT punches. Overnight shifts are not supported. Attendance mutations require a connection; failed requests do not show a successful check-in.

A completed, on-time Sunday shift waives **at most one** earlier charged late/leave date in that same week, even when Sunday is normally off. The earliest eligible date is selected deterministically. Sunday must have a real IN and final OUT covering the configured Sunday shift, no lateness/early exit/excess permission, and no leave override. Checking in without completing the shift earns nothing. The report shows recorded incidents, the waived date, net used count and remaining week status. One incident plus one waiver clears red; two incidents plus one waiver leaves red. Credit cannot be carried to another week or applied to imported opening counts. Daily logs show the state through their selected date; employee history labels Sunday waivers when the completed week is known. Annual usage subtracts the waiver from the year containing the waived date.

## Verify and build

```powershell
cd backend
.\gradlew.bat test bootJar
cd ../kumarbrooms
flutter test
flutter analyze
flutter build web --dart-define=API_BASE_URL=http://localhost:8080
flutter build apk --debug --dart-define=API_BASE_URL=http://10.0.2.2:8080
```

Backend tests use an isolated in-memory H2 database; they never require or alter the development PostgreSQL database. Integration coverage includes phone-only login, admin migration, PIN-reset revocation, refresh cookies, tenant isolation, opening audits and leave approval. Rule/history tests cover Sunday waiver eligibility and limits, cross-year weeks, lunch/permission boundaries and employment dates. Flutter tests cover persistent cookies across client restart, concurrent renewal, offline logout, IN ordering/colors, date navigation, waiver reporting and form error preservation.

Kotlin incremental compilation is disabled in `android/gradle.properties` to support Windows setups where the project and Flutter package cache are on different drives. This avoids the `this and base files have different roots` cache failure; Kotlin rebuilds can take longer.

Before a production rollout, configure the deployment's PostgreSQL credentials, JWT secret, HTTPS cookie settings and signed Android release build. No production deployment is performed by this implementation.
