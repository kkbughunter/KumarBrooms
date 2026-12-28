package com.astraval.kumarbrooms.modules.attendance;

import com.astraval.kumarbrooms.common.exception.UserNotFoundException;
import com.astraval.kumarbrooms.common.exception.UserAlreadyExistsException;
import com.astraval.kumarbrooms.common.exception.handler.GlobalExceptionHandler.AttendanceConflict;
import com.astraval.kumarbrooms.modules.organization.repo.OrganizationRepository;
import com.astraval.kumarbrooms.modules.role.entity.Role;
import com.astraval.kumarbrooms.modules.role.repo.RoleRepository;
import com.astraval.kumarbrooms.modules.user.entity.*;
import com.astraval.kumarbrooms.modules.user.repo.*;
import lombok.RequiredArgsConstructor;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import java.time.*;
import java.time.temporal.TemporalAdjusters;
import java.util.*;
import java.util.function.Function;
import java.util.stream.Collectors;

@Service @RequiredArgsConstructor @Transactional
public class AttendanceService {
    public static final ZoneId ZONE = ZoneId.of("Asia/Kolkata");
    private final AttendanceDayRepository days;
    private final AttendanceSettingsRepository settings;
    private final AttendanceAuditRepository audits;
    private final AttendanceOpeningRepository openings;
    private final UserRepository users;
    private final UserDetailRepository details;
    private final OrganizationRepository organizations;
    private final RoleRepository roles;
    private final UserRoleMapRepository roleMaps;
    private final PasswordEncoder encoder;
    private final Clock clock;

    public record EmployeeView(UUID id, String name, String type, String phone, LocalDate startDate, int openingCount, int openingYear, boolean active) {}
    public record Presence(UUID id, String name, String type, boolean in, boolean redThisWeek, int yearUsed, int remaining,
                           int weeklyRemainingIncidents, int weeklyWaived, LocalDate waivedDate, List<LocalTime> punches) {}
    public record DayView(LocalDate date, List<LocalTime> punches, String override, AttendanceRules.Result result) {}

    public EmployeeView createEmployee(UUID orgId, UUID actor, AttendanceRequests.Employee request) {
        if (users.existsByLoginPhone(request.phone())) throw new UserAlreadyExistsException("Phone number is already assigned");
        User user = new User();
        user.setOrg(organizations.findById(orgId).orElseThrow(() -> new UserNotFoundException("Organization not found")));
        user.setParentUser(users.getReferenceById(actor));
        user.setLoginPhone(request.phone()); user.setEmploymentType(request.type());
        user.setAttendanceStart(LocalDate.now(clock)); user.setPasswordHash(encoder.encode(request.pin()));
        users.saveAndFlush(user);
        UserDetail detail = new UserDetail(); detail.setUser(user); detail.setFullName(request.name().trim());
        // Existing account schema requires a unique email. Employees authenticate by phone only.
        detail.setEmail("employee-" + user.getUserId() + "@internal.invalid"); detail.setPhone(request.phone());
        details.save(detail);
        UserRoleMap map = new UserRoleMap(); map.setUser(user); map.setOrg(user.getOrg());
        map.setRole(roles.findById(Role.USER_ID).orElseThrow()); roleMaps.save(map);
        return employeeView(user, detail);
    }
    public List<EmployeeView> employees(UUID orgId) {
        return users.findAllEmployees(orgId).stream().map(u -> employeeView(u, details.findByUserId(u.getUserId()).orElseThrow())).toList();
    }
    private EmployeeView employeeView(User user, UserDetail detail) {
        int year = LocalDate.now(clock).getYear();
        int opening = openings.findByUserIdAndBalanceYear(user.getUserId(), year).map(AttendanceOpening::getUsedCount).orElse(0);
        return new EmployeeView(user.getUserId(), detail.getFullName(), user.getEmploymentType(), user.getLoginPhone(), user.getAttendanceStart(), opening, year, Boolean.TRUE.equals(user.getIsActive()));
    }
    /** Deactivated employees cannot sign in, are left out of the team list, and are signed out at once. */
    public void setActive(UUID orgId, UUID id, boolean active) {
        User user = users.lockEmployee(id, orgId).filter(u -> u.getEmploymentType() != null)
                .orElseThrow(() -> new UserNotFoundException("Employee not found"));
        user.setIsActive(active);
        user.setSessionVersion(UUID.randomUUID().toString());
        users.save(user);
    }
    public void resetPin(UUID orgId, UUID id, String pin) {
        User user = employee(orgId, id, true); user.setPasswordHash(encoder.encode(pin));
        user.setSessionVersion(UUID.randomUUID().toString());
        user.setFailedPinAttempts(0); user.setPinLockedUntil(null);
    }
    private User employee(UUID orgId, UUID id, boolean lock) {
        User user = (lock ? users.lockEmployee(id, orgId) : users.findByUserIdAndOrgId(id, orgId))
                .orElseThrow(() -> new UserNotFoundException("Employee not found"));
        if (user.getEmploymentType() == null || !Boolean.TRUE.equals(user.getIsActive())) throw new UserNotFoundException("Employee not found");
        return user;
    }
    public AttendanceSettings currentSettings(UUID orgId) {
        return policy(settings.findByOrgIdOrderByEffectiveFromAsc(orgId), LocalDate.now(clock), orgId);
    }
    private AttendanceSettings policy(List<AttendanceSettings> versions, LocalDate date, UUID orgId) {
        AttendanceSettings result = new AttendanceSettings(); result.setOrgId(orgId); result.setEffectiveFrom(date);
        for (AttendanceSettings version : versions) if (!version.getEffectiveFrom().isAfter(date)) result = version;
        return result;
    }
    public AttendanceSettings saveSettings(UUID orgId, AttendanceSettings value) {
        value.validateSchedule();
        if (value.getEffectiveFrom().isBefore(LocalDate.now(clock))) throw new IllegalArgumentException("Schedule changes must take effect today or later");
        value.setOrgId(orgId);
        value.setId(settings.findByOrgIdAndEffectiveFrom(orgId, value.getEffectiveFrom()).map(AttendanceSettings::getId).orElse(null));
        return settings.save(value);
    }
    public List<AttendanceSettings> settingsHistory(UUID orgId) { return settings.findByOrgIdOrderByEffectiveFromAsc(orgId); }

    public Map<String, Object> dashboard(UUID orgId, UUID viewer) {
        LocalDateTime now = LocalDateTime.now(clock);
        LocalDate today = now.toLocalDate();
        List<AttendanceSettings> versions = settings.findByOrgIdOrderByEffectiveFromAsc(orgId);
        AttendanceSettings current = policy(versions, today, orgId);
        LocalDate weekStart = today.with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY));
        LocalDate yearStart = today.withDayOfYear(1);
        LocalDate queryStart = yearStart.with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY));
        Map<UUID, Map<LocalDate, AttendanceDay>> rows = days.findByOrgIdAndWorkDateBetween(orgId, queryStart, today).stream()
                .collect(Collectors.groupingBy(AttendanceDay::getUserId, Collectors.toMap(AttendanceDay::getWorkDate, Function.identity())));
        List<Presence> presence = new ArrayList<>();
        int used = 0; boolean isIn = false; DayView ownDay = null; long revision = 0;
        for (User employee : users.findEmployees(orgId)) {
            Map<LocalDate, AttendanceDay> byDate = rows.getOrDefault(employee.getUserId(), Map.of());
            Set<LocalDate> waived = waivedDates(employee, byDate, versions, orgId, queryStart, today, now);
            LocalDate weekWaived = waived.stream().filter(d -> !d.isBefore(weekStart)).findFirst().orElse(null);
            boolean red = false;
            int incidents = 0;
            LocalDate start = employee.getAttendanceStart().isAfter(weekStart) ? employee.getAttendanceStart() : weekStart;
            for (LocalDate date = start; !date.isAfter(today); date = date.plusDays(1)) {
                var evaluation = view(date, byDate.get(date), policy(versions, date, orgId), now).result();
                if (evaluation.bonusCount() > 0 && (evaluation.leave() || evaluation.late()) && !waived.contains(date)) { red = true; incidents++; }
            }
            AttendanceDay row = byDate.get(today);
            boolean present = row != null && row.getPunches().size() % 2 == 1;
            String name = details.findByUserId(employee.getUserId()).map(UserDetail::getFullName).orElse("Employee");
            int employeeUsed = openings.findByUserIdAndBalanceYear(employee.getUserId(), today.getYear()).map(AttendanceOpening::getUsedCount).orElse(0);
            LocalDate from = employee.getAttendanceStart().isAfter(yearStart) ? employee.getAttendanceStart() : yearStart;
            for (LocalDate date = from; !date.isAfter(today); date = date.plusDays(1))
                employeeUsed += waived.contains(date) ? 0 : view(date, byDate.get(date), policy(versions, date, orgId), now).result().bonusCount();
            List<LocalTime> todayPunches = row == null ? List.of() : List.copyOf(row.getPunches());
            presence.add(new Presence(employee.getUserId(), name, employee.getEmploymentType(), present, red, employeeUsed, Math.max(0, current.getAnnualAllowance() - employeeUsed), incidents, weekWaived == null ? 0 : 1, weekWaived, todayPunches));
            if (employee.getUserId().equals(viewer)) {
                isIn = present; ownDay = view(today, row, current, now);
                revision = row == null ? 0 : row.getRevision();
                used = employeeUsed;
            }
        }
        presence.sort(Comparator.comparing(Presence::in).reversed().thenComparing(Presence::name, String.CASE_INSENSITIVE_ORDER));
        Map<String, Object> result = new LinkedHashMap<>();
        result.put("date", today); result.put("serverTime", now); result.put("in", isIn);
        result.put("revision", revision);
        result.put("employees", presence); result.put("bonusUsed", used); result.put("bonusLimit", current.getAnnualAllowance());
        result.put("year", today.getYear()); result.put("today", ownDay); result.put("schedule", current.rule(today));
        return result;
    }

    /** An employee's own home page, loaded by an admin for read-only viewing. Only employees of the admin's organization are found. */
    public Map<String, Object> employeeDashboard(UUID orgId, UUID employeeId) {
        employee(orgId, employeeId, false);
        return dashboard(orgId, employeeId);
    }

    public void saveOpening(UUID orgId, UUID actor, UUID id, AttendanceRequests.Opening value) {
        employee(orgId, id, true);
        int currentYear = LocalDate.now(clock).getYear();
        if (value.year() > currentYear) throw new IllegalArgumentException("Cannot import a future year's count");
        AttendanceOpening balance = openings.findByUserIdAndBalanceYear(id, value.year()).orElseGet(AttendanceOpening::new);
        AttendanceAudit audit = new AttendanceAudit();
        audit.setOrgId(orgId); audit.setUserId(id); audit.setActorId(actor);
        audit.setWorkDate(LocalDate.now(clock)); audit.setChangedAt(Instant.now(clock));
        audit.setReason(value.reason().trim());
        audit.setBeforeValue("Opening " + value.year() + ": " + balance.getUsedCount());
        audit.setAfterValue("Opening " + value.year() + ": " + value.count());
        balance.setOrgId(orgId); balance.setUserId(id); balance.setBalanceYear(value.year()); balance.setUsedCount(value.count());
        openings.save(balance); audits.save(audit);
    }

    /** Day log and week-to-date totals; annual totals include imported opening usage. */
    public Map<String, Object> team(UUID orgId, LocalDate selected) {
        LocalDateTime now = LocalDateTime.now(clock);
        if (selected.isAfter(now.toLocalDate()) || selected.getYear() < 2000)
            throw new IllegalArgumentException("Choose a date from 2000 through today");
        LocalDate monday = selected.with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY));
        LocalDate yearStart = selected.withDayOfYear(1);
        LocalDate queryStart = yearStart.with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY));
        var policies = settings.findByOrgIdOrderByEffectiveFromAsc(orgId);
        var current = policy(policies, selected, orgId);
        var allRows = days.findByOrgIdAndWorkDateBetween(orgId, queryStart, selected).stream()
                .collect(Collectors.groupingBy(AttendanceDay::getUserId, Collectors.toMap(AttendanceDay::getWorkDate, Function.identity())));
        var balances = openings.findByOrgIdAndBalanceYear(orgId, selected.getYear()).stream()
                .collect(Collectors.toMap(AttendanceOpening::getUserId, AttendanceOpening::getUsedCount));
        List<Map<String, Object>> team = new ArrayList<>();
        for (User user : users.findEmployees(orgId)) {
            var rows = allRows.getOrDefault(user.getUserId(), Map.of());
            Set<LocalDate> waived = waivedDates(user, rows, policies, orgId, queryStart, selected, now);
            LocalDate weekWaived = waived.stream().filter(d -> !d.isBefore(monday)).findFirst().orElse(null);
            int opening = balances.getOrDefault(user.getUserId(), 0);
            int annual = opening, late = 0, full = 0, half = 0, weekly = 0, annualLeave = 0, incidents = 0;
            boolean red = false;
            LocalDate start = queryStart.isAfter(user.getAttendanceStart()) ? queryStart : user.getAttendanceStart();
            for (LocalDate date = start; !date.isAfter(selected); date = date.plusDays(1)) {
                var r = view(date, rows.get(date), policy(policies, date, orgId), now).result();
                int count = waived.contains(date) ? 0 : r.bonusCount();
                if (!date.isBefore(yearStart)) { annual += count; if (r.leave()) annualLeave++; }
                if (!date.isBefore(monday)) {
                    weekly += count;
                    if (r.bonusCount() > 0 && r.late()) late++;
                    if (r.status().equals("FULL_DAY")) full++;
                    if (r.status().equals("HALF_DAY")) half++;
                    if (count > 0 && (r.leave() || r.late())) { red = true; incidents++; }
                }
            }
            var row = rows.get(selected);
            Map<String, Object> item = new LinkedHashMap<>();
            item.put("id", user.getUserId());
            item.put("name", details.findByUserId(user.getUserId()).map(UserDetail::getFullName).orElse("Employee"));
            item.put("type", user.getEmploymentType()); item.put("startDate", user.getAttendanceStart());
            item.put("in", row != null && row.getPunches().size() % 2 == 1); item.put("redThisWeek", red);
            item.put("day", selected.isBefore(user.getAttendanceStart()) ? null : view(selected, row, current, now));
            item.put("weeklyLate", late); item.put("weeklyFullLeave", full); item.put("weeklyHalfLeave", half);
            item.put("weeklyUsed", weekly); item.put("yearUsed", annual); item.put("yearLeave", annualLeave);
            item.put("weeklyWaived", weekWaived == null ? 0 : 1); item.put("waivedDate", weekWaived);
            item.put("weeklyRemainingIncidents", incidents); item.put("weekStatus", red ? "LATE_LEAVE" : "CLEAR");
            item.put("openingCount", opening); item.put("remaining", Math.max(0, current.getAnnualAllowance() - annual));
            team.add(item);
        }
        team.sort(Comparator.<Map<String, Object>, Boolean>comparing(e -> (Boolean)e.get("in")).reversed()
                .thenComparing(e -> e.get("name").toString(), String.CASE_INSENSITIVE_ORDER));
        return Map.of("date", selected, "weekStart", monday, "weekEnd", monday.plusDays(6), "year", selected.getYear(),
                "allowance", current.getAnnualAllowance(), "employees", team);
    }

    /** An employee's late days in one calendar year. Cancelled days (Sunday work) are not counted. */
    public Map<String, Object> yearSummary(UUID orgId, UUID userId, Integer year) {
        LocalDateTime now = LocalDateTime.now(clock);
        LocalDate today = now.toLocalDate();
        int selected = year == null ? today.getYear() : year;
        if (selected > today.getYear() || selected < 2000)
            throw new IllegalArgumentException("Choose a year from 2000 through this year");
        User employee = employee(orgId, userId, false);
        LocalDate yearStart = LocalDate.of(selected, 1, 1);
        LocalDate through = LocalDate.of(selected, 12, 31).isAfter(today) ? today : LocalDate.of(selected, 12, 31);
        LocalDate weekFrom = yearStart.with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY));
        var policies = settings.findByOrgIdOrderByEffectiveFromAsc(orgId);
        Map<LocalDate, AttendanceDay> rows = days.findByUserIdAndWorkDateBetween(userId, weekFrom, through).stream()
                .collect(Collectors.toMap(AttendanceDay::getWorkDate, Function.identity()));
        Set<LocalDate> waived = waivedDates(employee, rows, policies, orgId, weekFrom, through, now);
        List<Map<String, Object>> lateDays = new ArrayList<>();
        LocalDate first = employee.getAttendanceStart().isAfter(yearStart) ? employee.getAttendanceStart() : yearStart;
        for (LocalDate date = first; !date.isAfter(through); date = date.plusDays(1)) {
            var r = view(date, rows.get(date), policy(policies, date, orgId), now).result();
            if (!r.late() || waived.contains(date)) continue;
            Map<String, Object> day = new LinkedHashMap<>();
            day.put("date", date);
            day.put("punches", List.copyOf(rows.get(date).getPunches()));
            day.put("status", r.status());
            day.put("late", true);
            day.put("leave", false);
            day.put("count", 1);
            day.put("waived", false);
            day.put("future", false);
            lateDays.add(day);
        }
        Map<String, Object> result = new LinkedHashMap<>();
        result.put("year", selected);
        result.put("startYear", employee.getAttendanceStart().getYear());
        result.put("currentYear", today.getYear());
        result.put("lateCount", lateDays.size());
        result.put("lateDays", lateDays);
        return result;
    }

    /** One Monday-to-Sunday week, day by day, for every employee. Defaults to the current week. */
    public Map<String, Object> week(UUID orgId, LocalDate selected) {
        LocalDateTime now = LocalDateTime.now(clock);
        LocalDate today = now.toLocalDate();
        LocalDate reference = selected == null ? today : selected;
        if (reference.isAfter(today) || reference.getYear() < 2000)
            throw new IllegalArgumentException("Choose a week from 2000 through this week");
        LocalDate monday = reference.with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY));
        LocalDate sunday = monday.plusDays(6);
        var policies = settings.findByOrgIdOrderByEffectiveFromAsc(orgId);
        var rowsByUser = days.findByOrgIdAndWorkDateBetween(orgId, monday, sunday).stream()
                .collect(Collectors.groupingBy(AttendanceDay::getUserId, Collectors.toMap(AttendanceDay::getWorkDate, Function.identity())));
        List<Map<String, Object>> employees = new ArrayList<>();
        for (User user : users.findEmployees(orgId)) {
            var rows = rowsByUser.getOrDefault(user.getUserId(), Map.of());
            Set<LocalDate> waived = waivedDates(user, rows, policies, orgId, monday, sunday, now);
            List<Map<String, Object>> dayList = new ArrayList<>();
            int weekly = 0;
            for (LocalDate date = monday; !date.isAfter(sunday); date = date.plusDays(1)) {
                if (date.isBefore(user.getAttendanceStart())) continue;
                boolean future = date.isAfter(today);
                var r = view(date, rows.get(date), policy(policies, date, orgId), now).result();
                int count = waived.contains(date) || future ? 0 : r.bonusCount();
                weekly += count;
                Map<String, Object> day = new LinkedHashMap<>();
                day.put("date", date);
                day.put("punches", rows.get(date) == null ? List.of() : List.copyOf(rows.get(date).getPunches()));
                day.put("status", r.status());
                day.put("late", r.late());
                day.put("leave", r.leave());
                day.put("count", count);
                day.put("waived", waived.contains(date));
                day.put("future", future);
                dayList.add(day);
            }
            Map<String, Object> item = new LinkedHashMap<>();
            item.put("id", user.getUserId());
            item.put("name", details.findByUserId(user.getUserId()).map(UserDetail::getFullName).orElse("Employee"));
            item.put("weeklyUsed", weekly);
            item.put("days", dayList);
            employees.add(item);
        }
        employees.sort(Comparator.comparing(e -> e.get("name").toString(), String.CASE_INSENSITIVE_ORDER));
        Map<String, Object> result = new LinkedHashMap<>();
        result.put("weekStart", monday); result.put("weekEnd", sunday);
        result.put("currentWeek", monday.equals(today.with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY))));
        result.put("employees", employees);
        return result;
    }

    private Set<LocalDate> waivedDates(User user, Map<LocalDate, AttendanceDay> rows,
            List<AttendanceSettings> policies, UUID orgId, LocalDate from, LocalDate through, LocalDateTime now) {
        Set<LocalDate> waived = new HashSet<>();
        for (LocalDate monday = from.with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY));
             !monday.plusDays(6).isAfter(through); monday = monday.plusWeeks(1)) {
            LocalDate sunday = monday.plusDays(6);
            AttendanceDay work = rows.get(sunday);
            if (work == null || sunday.isBefore(user.getAttendanceStart())) continue;
            var punches = work.getPunches();
            var rule = policy(policies, sunday, orgId).rule(sunday);
            // A complete actual Sunday shift earns credit even when Sunday is normally off.
            if (punches.size() < 2 || punches.size() % 2 != 0 || punches.getFirst().isAfter(rule.inTime())
                    || punches.getLast().isBefore(rule.outTime()) || now.isBefore(sunday.atTime(rule.outTime()))
                    || work.getAttendanceOverride().equals("HALF_DAY") || work.getAttendanceOverride().equals("FULL_DAY")) continue;
            var workingRule = new AttendanceRules.Rule(true, rule.inTime(), rule.outTime(), rule.lunchStart(), rule.lunchEnd(), rule.lunchMinutes(), rule.permissionMinutes());
            if (AttendanceRules.evaluate(workingRule, punches, true, true, "AUTO").bonusCount() != 0) continue;
            for (LocalDate date = monday; date.isBefore(sunday); date = date.plusDays(1)) {
                if (date.isBefore(user.getAttendanceStart())) continue;
                var r = view(date, rows.get(date), policy(policies, date, orgId), now).result();
                if (r.bonusCount() > 0 && (r.late() || r.leave())) { waived.add(date); break; }
            }
        }
        return waived;
    }
    public Map<String, Object> punch(UUID orgId, UUID userId, AttendanceRequests.Punch request) {
        User user = employee(orgId, userId, true); // serializes concurrent creation/punch/correction for this employee
        LocalDateTime now = LocalDateTime.now(clock).withNano(0);
        LocalDate date = now.toLocalDate();
        if (date.isBefore(user.getAttendanceStart())) throw new IllegalArgumentException("Attendance has not started");
        AttendanceDay day = days.findByUserIdAndWorkDate(userId, date).orElseGet(() -> newDay(orgId, userId, date));
        boolean currentIn = day.getPunches().size() % 2 == 1;
        if (currentIn != request.expectedIn() || !date.equals(request.expectedDate()) || day.getRevision() != request.expectedRevision())
            throw new AttendanceConflict("Attendance changed. Refresh before checking in or out.");
        if (!day.getPunches().isEmpty() && !now.toLocalTime().isAfter(day.getPunches().getLast()))
            throw new AttendanceConflict("Please wait a moment before the next check in or out");
        if (day.getPunches().size() >= 100) throw new IllegalArgumentException("Daily punch limit reached. Contact your administrator.");
        day.getPunches().add(now.toLocalTime()); day.setRevision(day.getRevision() + 1); days.saveAndFlush(day);
        return dashboard(orgId, userId);
    }
    private AttendanceDay newDay(UUID orgId, UUID userId, LocalDate date) {
        AttendanceDay day = new AttendanceDay(); day.setOrgId(orgId); day.setUserId(userId); day.setWorkDate(date); return day;
    }
    private DayView view(LocalDate date, AttendanceDay day, AttendanceSettings policy, LocalDateTime now) {
        List<LocalTime> punches = day == null ? List.of() : List.copyOf(day.getPunches());
        String override = day == null ? "AUTO" : day.getAttendanceOverride();
        AttendanceRules.Rule rule = policy.rule(date);
        boolean closed = date.isBefore(now.toLocalDate());
        boolean finalized = closed || date.equals(now.toLocalDate()) && !now.toLocalTime().isBefore(rule.outTime());
        return new DayView(date, punches, override, AttendanceRules.evaluate(rule, punches, finalized, closed, override));
    }
    public Map<String, Object> history(UUID orgId, UUID userId, LocalDate from, LocalDate to) {
        User employee = employee(orgId, userId, false);
        if (from.isAfter(to) || to.isAfter(LocalDate.now(clock)) || java.time.temporal.ChronoUnit.DAYS.between(from, to) > 366)
            throw new IllegalArgumentException("Choose a past date range of at most 366 days");
        List<AttendanceSettings> policies = settings.findByOrgIdOrderByEffectiveFromAsc(orgId);
        LocalDate weekFrom = from.with(TemporalAdjusters.previousOrSame(DayOfWeek.MONDAY));
        LocalDate weekThrough = to.with(TemporalAdjusters.nextOrSame(DayOfWeek.SUNDAY));
        if (weekThrough.isAfter(LocalDate.now(clock))) weekThrough = LocalDate.now(clock);
        Map<LocalDate, AttendanceDay> rows = days.findByUserIdAndWorkDateBetween(userId, weekFrom, weekThrough).stream().collect(Collectors.toMap(AttendanceDay::getWorkDate, Function.identity()));
        List<DayView> result = new ArrayList<>();
        LocalDateTime now = LocalDateTime.now(clock);
        for (LocalDate date = from.isBefore(employee.getAttendanceStart()) ? employee.getAttendanceStart() : from; !date.isAfter(to); date = date.plusDays(1))
            result.add(view(date, rows.get(date), policy(policies, date, orgId), now));
        Set<LocalDate> waived = waivedDates(employee, rows, policies, orgId, weekFrom, weekThrough, now);
        int netUsed = result.stream().mapToInt(d -> waived.contains(d.date()) ? 0 : d.result().bonusCount()).sum();
        return Map.of("days", result, "waivedDates", waived, "netUsed", netUsed,
                "audits", audits.findByOrgIdAndUserIdAndWorkDateBetweenOrderByChangedAtDesc(orgId, userId, from, to));
    }
    public DayView correct(UUID orgId, UUID actor, UUID userId, LocalDate date, AttendanceRequests.Correction value) {
        User employee = employee(orgId, userId, true);
        LocalDateTime now = LocalDateTime.now(clock);
        if (date.isAfter(now.toLocalDate()) || date.isBefore(employee.getAttendanceStart())) throw new IllegalArgumentException("Choose a date between employment start and today");
        LocalTime previous = null;
        for (LocalTime stamp : value.punches()) {
            if (previous != null && !stamp.isAfter(previous)) throw new IllegalArgumentException("Punches must be strictly increasing, alternating IN then OUT");
            if (date.equals(now.toLocalDate()) && stamp.isAfter(now.toLocalTime())) throw new IllegalArgumentException("Punches cannot be in the future");
            previous = stamp;
        }
        AttendanceDay day = days.findByUserIdAndWorkDate(userId, date).orElseGet(() -> newDay(orgId, userId, date));
        AttendanceAudit audit = new AttendanceAudit(); audit.setOrgId(orgId); audit.setUserId(userId); audit.setWorkDate(date);
        audit.setActorId(actor); audit.setChangedAt(Instant.now(clock)); audit.setReason(value.reason().trim());
        audit.setBeforeValue(day.getAttendanceOverride() + " " + day.getPunches());
        day.getPunches().clear(); day.getPunches().addAll(value.punches()); day.setAttendanceOverride(value.override());
        day.setRevision(day.getRevision() + 1);
        audit.setAfterValue(day.getAttendanceOverride() + " " + day.getPunches());
        days.save(day); audits.save(audit);
        return view(date, day, policy(settings.findByOrgIdOrderByEffectiveFromAsc(orgId), date, orgId), now);
    }
}
