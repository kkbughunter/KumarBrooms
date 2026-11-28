# Attendance Implementation Plan

> **For agentic workers:** Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Deliver employee PIN login, attendance, presence, bonus leave and admin management.
**Architecture:** Server-authoritative date-based attendance with effective-dated rules; Flutter consumes organization-scoped APIs.
**Tech Stack:** Existing Flutter/Dart, Spring Boot/Java 21, JPA/PostgreSQL.
**Spec:** ../specs/2026-11-28-attendance-design.md

## Global Constraints
- At most one bonus-leave count per date; late/half/full each count one.
- Permission gaps within allowance are excused; only one lunch per date.
- Preserve admin login and organization isolation; hash PINs.
- Asia/Kolkata business clock; no overnight shifts.

## Review Focus
- Repeated/stale punches must not toggle a second time.
- No historical absence before employee start date or on nonworking days.
- Lunch without return must remain provisional until shift end.
- Settings and corrections must preserve history and organization boundaries.
- Network errors must not show a successful punch or lose form input.

### Task 1: Rules
Files: modules/attendance/AttendanceRules.java; AttendanceRulesTest.java.
Interface: evaluate(Rule, List<LocalTime>, boolean finalized, boolean dateClosed, String override) -> Result.
- [x] Add failing cases for late/early, lunch, permission boundaries, half/full leave and missing OUT.
- [x] Run Gradle test, implement pure calculator, rerun tests.

### Task 2: Backend
Files: modules/attendance/*; existing auth service/request and user entity/repositories.
Interfaces: GET /api/attendance/dashboard, POST /api/attendance/punch (expectedIn); admin employees/settings/history/correction APIs.
- [x] Add integration tests using isolated H2 test database for login, scope, stale state, settings, corrections and audit.
- [x] Implement persistence, services, controllers and validation; run backend suite.

### Task 3: Flutter
Files: features/attendance/*, features/home/*, features/auth/*.
Interface: AttendanceService wraps the new APIs and is provided via AuthService.
- [x] Add failing widget tests for action toggle, presence color, allowance and errors.
- [x] Implement employee dashboard, admin employee/settings/history forms and phone/PIN login.
- [x] Run flutter test, flutter analyze and flutter build web.

### Task 4: Delivery
- [x] Review the full diff, fix important findings, rerun affected checks.
- [x] Document configuration, defaults, launch commands and verified limitations.

## Execution ledger
- User explicitly requested implementation; proceed without another design/plan approval.
- Work on feat/employee-attendance in the current checkout; no external publication or merge.
- Implementation decisions are recorded in the spec; configurable defaults are visible to admins.
- Baseline: Flutter's existing test passed. Backend context test failed because local PostgreSQL database `kumarbrooms` does not exist. Added test-only H2 configuration; production database configuration is unchanged.
- Rule coverage: 11 calculator tests pass. History coverage: 4 integration tests verify employment start, nonworking days, weekly reset/corrections, Sunday schedules, effective dates and annual reset.
- API coverage: 2 HTTP integration scenarios cover hashed PIN login, lockout, employee/admin and organization isolation, duplicate phone rejection, correction audit, invalid times, invalid settings and stale requests.
- Independent review found a stale-punch parity replay. Added failing API regression (expected 409, observed 200), then business date/revision validation under the employee lock; both punches and corrections increment revision. Regression and full backend suite pass (18 tests).
- Flutter: 5 tests pass, covering action/state, error handling, weekly red names, personal ratio, leading-zero PIN submission and correction reason/error preservation. Analyzer reports no issues.
- Backend bootJar, Flutter web and Android debug APK builds pass. APK is configured for the Android emulator API at http://10.0.2.2:8080.
- Android's initial build failed in shared_preferences_android because Kotlin incremental cache paths crossed C: and D: drives. Disabled Kotlin incremental compilation in android/gradle.properties, documented the tradeoff, and verified the full APK build succeeds.
- Captured and visually inspected docs/attendance-preview.png with sample data at a 390-pixel logical width. Icons, button, team statuses, red names and ratio display correctly. Temporary capture test removed; production test suite remains portable.
- Ruling: permission allowance applies to intermediate breaks and excess lunch; first-arrival lateness and final early departure retain the requested one-day penalty. Same schedule applies to both employee types. These defaults are documented and can be extended if the business needs different schedules.
- Delivery: changes remain in the current workspace on feat/employee-attendance; no merge, push or deployment. No production database changes. Local PostgreSQL still needs the database created/configured as described in README.
