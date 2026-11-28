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

Create an organization from the login screen to obtain the first administrator. Admins sign in with organization code, email and password. Create employees under **Employees & attendance**; employees use organization code, phone and the six-digit PIN set by the admin. Leading zeros are preserved. PINs are hashed, and five failed PIN attempts lock the account for 15 minutes; an admin PIN reset clears the lock.

## What is included

- Full-time / part-time employee creation and PIN reset.
- Single round employee Check In/Out button; timestamped punches use server time in Asia/Kolkata.
- Shared presence list refreshed every 15 seconds, on resume and after punches.
- Personal calendar-year bonus-leave usage; at most one count per date. Late arrival, half-day leave and full-day leave each count one. Actual usage can exceed the allowance and remains visible.
- Working-day selection, week start, yearly allowance, and separate weekday/Sunday shifts, lunch windows, lunch duration and permission allowance.
- Employee history, dated corrections, leave overrides and an audit trail with actor, reason, old values and new values.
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

Names turn red for half/full leave in the current configured week, not for lateness alone. Corrections recalculate totals and highlighting. `PRESENT` explicitly excuses the bonus deduction; `AUTO` calculates it from punches. Presence itself always comes from IN/OUT punches. Overnight shifts are not supported. Attendance mutations require a connection; failed requests do not show a successful check-in.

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

Backend tests use an isolated in-memory H2 database; they never require or alter the development PostgreSQL database. Integration coverage includes actual HTTP authentication/cookies, access controls, duplicate phone rejection, stale requests, PIN lockout and correction history. Rule/history tests cover lunch and permission boundaries, Sunday, annual reset, employment dates and weekly colors. Flutter tests cover employee actions, personal totals and admin form error preservation.

Kotlin incremental compilation is disabled in `android/gradle.properties` to support Windows setups where the project and Flutter package cache are on different drives. This avoids the `this and base files have different roots` cache failure; Kotlin rebuilds can take longer.

Before a production rollout, configure the deployment's PostgreSQL credentials, JWT secret, HTTPS cookie settings and signed Android release build. No production deployment is performed by this implementation.
