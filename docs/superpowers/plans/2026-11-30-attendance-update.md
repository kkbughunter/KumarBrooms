# Attendance update implementation plan

> **For agentic workers:** Use superpowers:executing-plans to implement this plan task-by-task.

**Goal:** Persistent phone/PIN login and simple employee attendance with four admin tabs.

**Architecture:** Extend the existing Flutter / Spring application. Server remains authoritative for dates, attendance, organization access and leave counts. Preserve existing attendance corrections.

**Spec:** User's eight requirements, approved for direct implementation on 30-11-2026.

## Constraints and decisions
- Phone and six-digit PIN for both roles, without org code. Reject ambiguous legacy phone numbers; prevent new duplicates across organizations.
- Existing admins verify their existing credentials to set a PIN. Never invent an admin PIN.
- Persist renewable session cookies, not plaintext PINs. Access expiry renews automatically; retain local identity on transient errors. Explicit logout clears device cookies.
- Home, Log, Report, Setup bottom navigation. Log selects a date; Report selects a Monday-Sunday week.
- Opening annual used count is prior attendance usage added to calculated usage since employment start. Store its year and audit adjustments.
- Remaining leave is annual allowance minus used count. Used count may exceed allowance; available count has a zero floor.
- Both boards sort IN first, with green IN badge only. Whole card becomes light red on late/leave through Sunday.
- Display DD-MM-YYYY and hh:mm:ss AM/PM in IST; keep ISO formats on API boundaries.

## Review focus
- Legacy admin transition must verify password; duplicate phones must never select an arbitrary org.
- Concurrent expired requests share refresh; transient refresh failure must not log out.
- Year/week boundaries must not leak opening balances or red flags across periods.
- Historical logs must not mark days before a late incident red.
- Opening count changes must retain tenant isolation and audit records.

## Tasks
- [x] Add integration tests for no-org phone login, admin PIN setup, refresh, opening balance, logs/report and weekly highlight.
- [x] Implement auth DTO/service/controller changes and persistent session handling.
- [x] Implement per-employee annual opening count, audited adjustments and team log/report APIs.
- [x] Add Flutter login/setup-PIN, shared formatters, simplified employee board and admin tabs.
- [x] Add employee leave requests and admin approval/rejection (user confirmed workflow).
- [x] Add same-week Sunday waiver, earliest charged late/leave date only, one maximum; report gross/net counts, waived date and team week status.
- [ ] Finish behavior tests, analyzer and builds.
- [ ] Finish review and verification documentation.

## Execution record
- Direct implementation authorized; staying on existing feat/employee-attendance branch with clean initial worktree.
- User added approved leave requests and Sunday waiver during implementation; integrated without changing the existing attendance rules for raw daily results.
- Independent review found current-week end-date selection, offline logout and PIN-reset session revocation issues. Fixed all three, with session revocation and logout regression tests.
- Duplicate phone migration now fails startup explicitly and enforces a global database unique index.
