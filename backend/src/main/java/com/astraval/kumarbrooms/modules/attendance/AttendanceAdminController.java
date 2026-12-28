package com.astraval.kumarbrooms.modules.attendance;
import com.astraval.kumarbrooms.common.util.*;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.http.HttpStatus;
import org.springframework.web.bind.annotation.*;
import java.time.LocalDate;
import java.util.*;
@RestController @RequiredArgsConstructor @RequestMapping("/api/admin/attendance")
public class AttendanceAdminController {
    private final AttendanceService service;
    private final SecurityUtil security;
    private final LeaveRequestService leave;
    @GetMapping("/leave-requests") public ApiResponse<List<Map<String,Object>>> leaveRequests() {
        return ApiResponseFactory.success("Leave requests", leave.list(security.getCurrentOrgId(), security.getCurrentUserId(), true));
    }
    @PutMapping("/leave-requests/{id}") public ApiResponse<LeaveRequest> decideLeave(@PathVariable UUID id, @Valid @RequestBody AttendanceRequests.LeaveDecision value) {
        return ApiResponseFactory.success("Request updated", leave.decide(security.getCurrentOrgId(), security.getCurrentUserId(), id, value));
    }
    @GetMapping("/team") public ApiResponse<Map<String,Object>> team(@RequestParam LocalDate date) {
        return ApiResponseFactory.success("Team attendance", service.team(security.getCurrentOrgId(), date));
    }
    @GetMapping("/employees/{id}/dashboard") public ApiResponse<Map<String,Object>> employeeDashboard(@PathVariable UUID id) {
        return ApiResponseFactory.success("Employee attendance", service.employeeDashboard(security.getCurrentOrgId(), id));
    }
    @PutMapping("/employees/{id}/opening") public ApiResponse<Void> opening(@PathVariable UUID id, @Valid @RequestBody AttendanceRequests.Opening value) {
        service.saveOpening(security.getCurrentOrgId(), security.getCurrentUserId(), id, value);
        return ApiResponseFactory.success("Opening count saved", null);
    }
    @GetMapping("/employees") public ApiResponse<List<AttendanceService.EmployeeView>> employees() {
        return ApiResponseFactory.success("Employees", service.employees(security.getCurrentOrgId()));
    }
    @PostMapping("/employees") @ResponseStatus(HttpStatus.CREATED)
    public ApiResponse<AttendanceService.EmployeeView> create(@Valid @RequestBody AttendanceRequests.Employee value) {
        return ApiResponseFactory.success("Employee created", service.createEmployee(security.getCurrentOrgId(), security.getCurrentUserId(), value));
    }
    @PutMapping("/employees/{id}/active") public ApiResponse<Void> setActive(@PathVariable UUID id, @Valid @RequestBody AttendanceRequests.Active value) {
        service.setActive(security.getCurrentOrgId(), id, value.active());
        return ApiResponseFactory.success(value.active() ? "Employee activated" : "Employee deactivated", null);
    }
    @PutMapping("/employees/{id}/pin") public ApiResponse<Void> reset(@PathVariable UUID id, @Valid @RequestBody AttendanceRequests.Pin value) {
        service.resetPin(security.getCurrentOrgId(), id, value.pin()); return ApiResponseFactory.success("PIN updated", null);
    }
    @GetMapping("/settings") public ApiResponse<AttendanceSettings> settings() {
        return ApiResponseFactory.success("Settings", service.currentSettings(security.getCurrentOrgId()));
    }
    @GetMapping("/settings/history") public ApiResponse<List<AttendanceSettings>> settingsHistory() {
        return ApiResponseFactory.success("Schedule versions", service.settingsHistory(security.getCurrentOrgId()));
    }
    @PutMapping("/settings") public ApiResponse<AttendanceSettings> save(@Valid @RequestBody AttendanceSettings value) {
        return ApiResponseFactory.success("Settings saved", service.saveSettings(security.getCurrentOrgId(), value));
    }
    @GetMapping("/history/{id}") public ApiResponse<Map<String,Object>> history(@PathVariable UUID id, @RequestParam LocalDate from, @RequestParam LocalDate to) {
        return ApiResponseFactory.success("History", service.history(security.getCurrentOrgId(), id, from, to));
    }
    @PutMapping("/days/{id}/{date}") public ApiResponse<AttendanceService.DayView> correct(@PathVariable UUID id, @PathVariable LocalDate date, @Valid @RequestBody AttendanceRequests.Correction value) {
        return ApiResponseFactory.success("Attendance adjusted", service.correct(security.getCurrentOrgId(), security.getCurrentUserId(), id, date, value));
    }
}
