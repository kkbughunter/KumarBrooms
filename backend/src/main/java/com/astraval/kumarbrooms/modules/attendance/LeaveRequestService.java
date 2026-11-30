package com.astraval.kumarbrooms.modules.attendance;

import com.astraval.kumarbrooms.common.exception.UserNotFoundException;
import com.astraval.kumarbrooms.common.exception.handler.GlobalExceptionHandler.AttendanceConflict;
import com.astraval.kumarbrooms.modules.user.entity.User;
import com.astraval.kumarbrooms.modules.user.repo.*;
import lombok.RequiredArgsConstructor;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;
import java.time.*;
import java.util.*;

@Service @RequiredArgsConstructor @Transactional
public class LeaveRequestService {
    private final LeaveRequestRepository requests;
    private final UserRepository users;
    private final UserDetailRepository details;
    private final AttendanceSettingsRepository settings;
    private final AttendanceDayRepository days;
    private final AttendanceAuditRepository audits;
    private final Clock clock;

    private User employee(UUID orgId, UUID id) {
        var user = users.lockEmployee(id, orgId).orElseThrow(() -> new UserNotFoundException("Employee not found"));
        if (user.getEmploymentType() == null || !user.getIsActive()) throw new UserNotFoundException("Employee not found");
        return user;
    }
    private boolean working(UUID orgId, LocalDate date) {
        var policy = new AttendanceSettings();
        for (var version : settings.findByOrgIdOrderByEffectiveFromAsc(orgId))
            if (!version.getEffectiveFrom().isAfter(date)) policy = version;
        return policy.rule(date).working();
    }
    public LeaveRequest submit(UUID orgId, UUID userId, AttendanceRequests.Leave value) {
        var user = employee(orgId, userId);
        var today = LocalDate.now(clock);
        if (value.date().isBefore(today) || value.date().isAfter(today.plusDays(366)) || value.date().isBefore(user.getAttendanceStart()))
            throw new IllegalArgumentException("Choose today or a date within the next year");
        if (!working(orgId, value.date())) throw new IllegalArgumentException("This date is not a working day");
        if (requests.existsByUserIdAndWorkDateAndStatusIn(userId, value.date(), List.of("PENDING", "APPROVED")))
            throw new AttendanceConflict("A leave request already exists for this date");
        var request = new LeaveRequest(); request.setOrgId(orgId); request.setUserId(userId);
        request.setWorkDate(value.date()); request.setLeaveType(value.type()); request.setReason(value.reason().trim());
        request.setRequestedAt(Instant.now(clock));
        return requests.save(request);
    }
    public List<Map<String, Object>> list(UUID orgId, UUID viewer, boolean admin) {
        var result = admin ? requests.findByOrgIdOrderByRequestedAtDesc(orgId) : requests.findByOrgIdAndUserIdOrderByRequestedAtDesc(orgId, viewer);
        result.sort(Comparator.comparing((LeaveRequest r) -> !r.getStatus().equals("PENDING")));
        return result.stream().map(r -> {
            Map<String,Object> row = new LinkedHashMap<>();
            row.put("id", r.getId()); row.put("userId", r.getUserId());
            row.put("name", details.findByUserId(r.getUserId()).map(d -> d.getFullName()).orElse("Employee"));
            row.put("date", r.getWorkDate()); row.put("type", r.getLeaveType()); row.put("reason", r.getReason());
            row.put("status", r.getStatus()); row.put("requestedAt", r.getRequestedAt());
            row.put("decisionReason", r.getDecisionReason()); row.put("decidedAt", r.getDecidedAt());
            return row;
        }).toList();
    }
    public LeaveRequest decide(UUID orgId, UUID actor, UUID id, AttendanceRequests.LeaveDecision value) {
        var request = requests.lockRequest(id, orgId).orElseThrow(() -> new UserNotFoundException("Leave request not found"));
        employee(orgId, request.getUserId());
        if (!request.getStatus().equals("PENDING")) throw new AttendanceConflict("This request has already been decided");
        if (value.status().equals("APPROVED")) {
            if (!working(orgId, request.getWorkDate())) throw new IllegalArgumentException("This date is no longer a working day");
            var day = days.findByUserIdAndWorkDate(request.getUserId(), request.getWorkDate()).orElseGet(() -> {
                var created = new AttendanceDay(); created.setOrgId(orgId); created.setUserId(request.getUserId()); created.setWorkDate(request.getWorkDate()); return created;
            });
            if (!day.getAttendanceOverride().equals("AUTO")) throw new AttendanceConflict("Attendance was already adjusted. Review it in Log before approving.");
            var audit = new AttendanceAudit(); audit.setOrgId(orgId); audit.setUserId(request.getUserId());
            audit.setActorId(actor); audit.setWorkDate(request.getWorkDate()); audit.setChangedAt(Instant.now(clock));
            audit.setReason(value.reason().trim());
            audit.setBeforeValue(day.getAttendanceOverride() + " " + day.getPunches());
            day.setAttendanceOverride(request.getLeaveType()); day.setRevision(day.getRevision() + 1);
            audit.setAfterValue(day.getAttendanceOverride() + " " + day.getPunches() + " request " + id);
            days.save(day); audits.save(audit);
        }
        request.setStatus(value.status()); request.setDecisionReason(value.reason().trim());
        request.setDecidedBy(actor); request.setDecidedAt(Instant.now(clock));
        return request;
    }
}
