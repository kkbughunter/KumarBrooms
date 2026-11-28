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
    @GetMapping("/employees") public ApiResponse<List<AttendanceService.EmployeeView>> employees() {
        return ApiResponseFactory.success("Employees", service.employees(security.getCurrentOrgId()));
    }
    @PostMapping("/employees") @ResponseStatus(HttpStatus.CREATED)
    public ApiResponse<AttendanceService.EmployeeView> create(@Valid @RequestBody AttendanceRequests.Employee value) {
        return ApiResponseFactory.success("Employee created", service.createEmployee(security.getCurrentOrgId(), security.getCurrentUserId(), value));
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
