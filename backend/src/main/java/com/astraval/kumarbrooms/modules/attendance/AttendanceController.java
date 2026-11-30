package com.astraval.kumarbrooms.modules.attendance;
import com.astraval.kumarbrooms.common.util.*;
import jakarta.validation.Valid;
import lombok.RequiredArgsConstructor;
import org.springframework.web.bind.annotation.*;
import java.util.Map;
@RestController @RequiredArgsConstructor @RequestMapping("/api/attendance")
public class AttendanceController {
    private final AttendanceService service;
    private final SecurityUtil security;
    private final LeaveRequestService leave;
    @GetMapping("/leave-requests") public ApiResponse<java.util.List<Map<String,Object>>> leaveRequests() {
        return ApiResponseFactory.success("Leave requests", leave.list(security.getCurrentOrgId(), security.getCurrentUserId(), false));
    }
    @PostMapping("/leave-requests") @ResponseStatus(org.springframework.http.HttpStatus.CREATED)
    public ApiResponse<LeaveRequest> requestLeave(@Valid @RequestBody AttendanceRequests.Leave value) {
        return ApiResponseFactory.success("Request sent", leave.submit(security.getCurrentOrgId(), security.getCurrentUserId(), value));
    }
    @GetMapping("/dashboard") public ApiResponse<Map<String,Object>> dashboard() {
        return ApiResponseFactory.success("Attendance", service.dashboard(security.getCurrentOrgId(), security.getCurrentUserId()));
    }
    @PostMapping("/punch") public ApiResponse<Map<String,Object>> punch(@Valid @RequestBody AttendanceRequests.Punch value) {
        return ApiResponseFactory.success("Attendance recorded", service.punch(security.getCurrentOrgId(), security.getCurrentUserId(), value));
    }
}
