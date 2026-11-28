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
    private final UserRepository users;
    private final UserDetailRepository details;
    private final OrganizationRepository organizations;
    private final RoleRepository roles;
    private final UserRoleMapRepository roleMaps;
    private final PasswordEncoder encoder;
    private final Clock clock;

    public record EmployeeView(UUID id, String name, String type, String phone, LocalDate startDate) {}
    public record Presence(UUID id, String name, String type, boolean in, boolean redThisWeek) {}
    public record DayView(LocalDate date, List<LocalTime> punches, String override, AttendanceRules.Result result) {}

    public EmployeeView createEmployee(UUID orgId, UUID actor, AttendanceRequests.Employee request) {
        if (users.phoneExists(orgId, request.phone())) throw new UserAlreadyExistsException("Phone number is already assigned in this organization");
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
        return users.findEmployees(orgId).stream().map(u -> employeeView(u, details.findByUserId(u.getUserId()).orElseThrow())).toList();
    }
    private EmployeeView employeeView(User user, UserDetail detail) {
        return new EmployeeView(user.getUserId(), detail.getFullName(), user.getEmploymentType(), user.getLoginPhone(), user.getAttendanceStart());
    }
    public void resetPin(UUID orgId, UUID id, String pin) {
        User user = employee(orgId, id, true); user.setPasswordHash(encoder.encode(pin));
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
        LocalDate weekStart = today.with(TemporalAdjusters.previousOrSame(DayOfWeek.of(current.getWeekStart())));
        LocalDate yearStart = today.withDayOfYear(1);
        LocalDate queryStart = weekStart.isBefore(yearStart) ? weekStart : yearStart;
        Map<UUID, Map<LocalDate, AttendanceDay>> rows = days.findByOrgIdAndWorkDateBetween(orgId, queryStart, today).stream()
                .collect(Collectors.groupingBy(AttendanceDay::getUserId, Collectors.toMap(AttendanceDay::getWorkDate, Function.identity())));
        List<Presence> presence = new ArrayList<>();
        int used = 0; boolean isIn = false; DayView ownDay = null; long revision = 0;
        for (User employee : users.findEmployees(orgId)) {
            Map<LocalDate, AttendanceDay> byDate = rows.getOrDefault(employee.getUserId(), Map.of());
            boolean red = false;
            LocalDate start = employee.getAttendanceStart().isAfter(weekStart) ? employee.getAttendanceStart() : weekStart;
            for (LocalDate date = start; !date.isAfter(today); date = date.plusDays(1)) {
                if (view(date, byDate.get(date), policy(versions, date, orgId), now).result().leave()) red = true;
            }
            AttendanceDay row = byDate.get(today);
            boolean present = row != null && row.getPunches().size() % 2 == 1;
            String name = details.findByUserId(employee.getUserId()).map(UserDetail::getFullName).orElse("Employee");
            presence.add(new Presence(employee.getUserId(), name, employee.getEmploymentType(), present, red));
            if (employee.getUserId().equals(viewer)) {
                isIn = present; ownDay = view(today, row, current, now);
                revision = row == null ? 0 : row.getRevision();
                LocalDate from = employee.getAttendanceStart().isAfter(yearStart) ? employee.getAttendanceStart() : yearStart;
                for (LocalDate date = from; !date.isAfter(today); date = date.plusDays(1))
                    used += view(date, byDate.get(date), policy(versions, date, orgId), now).result().bonusCount();
            }
        }
        presence.sort(Comparator.comparing(Presence::name, String.CASE_INSENSITIVE_ORDER));
        Map<String, Object> result = new LinkedHashMap<>();
        result.put("date", today); result.put("serverTime", now); result.put("in", isIn);
        result.put("revision", revision);
        result.put("employees", presence); result.put("bonusUsed", used); result.put("bonusLimit", current.getAnnualAllowance());
        result.put("year", today.getYear()); result.put("today", ownDay); result.put("schedule", current.rule(today));
        return result;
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
        Map<LocalDate, AttendanceDay> rows = days.findByUserIdAndWorkDateBetween(userId, from, to).stream().collect(Collectors.toMap(AttendanceDay::getWorkDate, Function.identity()));
        List<DayView> result = new ArrayList<>();
        LocalDateTime now = LocalDateTime.now(clock);
        for (LocalDate date = from.isBefore(employee.getAttendanceStart()) ? employee.getAttendanceStart() : from; !date.isAfter(to); date = date.plusDays(1))
            result.add(view(date, rows.get(date), policy(policies, date, orgId), now));
        return Map.of("days", result, "audits", audits.findByOrgIdAndUserIdAndWorkDateBetweenOrderByChangedAtDesc(orgId, userId, from, to));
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
