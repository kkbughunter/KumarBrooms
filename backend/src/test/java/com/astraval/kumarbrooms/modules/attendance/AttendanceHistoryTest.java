package com.astraval.kumarbrooms.modules.attendance;
import com.astraval.kumarbrooms.modules.auth.request.RegisterRequest;
import com.astraval.kumarbrooms.modules.auth.service.AuthService;
import com.astraval.kumarbrooms.modules.user.repo.UserRepository;
import org.junit.jupiter.api.*;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.context.annotation.Import;
import org.springframework.transaction.annotation.Transactional;
import java.time.*;
import java.util.*;
import static org.junit.jupiter.api.Assertions.*;

@SpringBootTest @Transactional @Import(AttendanceTestClock.class)
class AttendanceHistoryTest {
    @Autowired AttendanceService service;
    @Autowired AttendanceSettingsRepository settings;
    @Autowired UserRepository users;
    @Autowired AuthService auth;
    UUID org; UUID admin; UUID employee;
    @BeforeEach void setup() {
        String code = "h" + UUID.randomUUID().toString().substring(0, 8);
        RegisterRequest registration = new RegisterRequest();
        registration.setOrgCode(code); registration.setOrgName("History Test"); registration.setFullName("Admin");
        registration.setEmail(code + "@example.com"); registration.setPassword("Password123!");
        var result = auth.register(registration); org = UUID.fromString(result.getOrgId()); admin = UUID.fromString(result.getUserId());
        employee = service.createEmployee(org, admin, new AttendanceRequests.Employee("Employee", "FULL_TIME", "9876543210", "012345")).id();
    }
    @Test void noAbsenceBeforeEmploymentAndSundayIsOffByDefault() {
        assertEquals(0, service.dashboard(org, employee).get("bonusUsed"));
        users.findById(employee).orElseThrow().setAttendanceStart(LocalDate.of(2026,11,16));
        assertEquals(11, service.dashboard(org, employee).get("bonusUsed"));
        var people = (List<?>) service.dashboard(org, employee).get("employees");
        assertTrue(((AttendanceService.Presence) people.getFirst()).redThisWeek());
    }
    @Test void oldWeekLeaveDoesNotColorCurrentWeekAndCorrectionRecalculates() {
        users.findById(employee).orElseThrow().setAttendanceStart(LocalDate.of(2026,11,21));
        for (int d=23; d<=28; d++) service.correct(org, admin, employee, LocalDate.of(2026,11,d), new AttendanceRequests.Correction(List.of(), "PRESENT", "Approved attendance"));
        var people = (List<?>) service.dashboard(org, employee).get("employees");
        assertFalse(((AttendanceService.Presence) people.getFirst()).redThisWeek());
        assertEquals(1, service.dashboard(org, employee).get("bonusUsed"));
        service.correct(org, admin, employee, LocalDate.of(2026,11,25), new AttendanceRequests.Correction(List.of(), "HALF_DAY", "Half day"));
        assertEquals(2, service.dashboard(org, employee).get("bonusUsed"));
        assertTrue(((AttendanceService.Presence)((List<?>)service.dashboard(org, employee).get("employees")).getFirst()).redThisWeek());
    }
    @Test void settingsApplyByDateAndSundayUsesSpecialShift() {
        users.findById(employee).orElseThrow().setAttendanceStart(LocalDate.of(2026,11,22));
        var old = new AttendanceSettings(); old.setOrgId(org); old.setEffectiveFrom(LocalDate.of(2026,11,22)); old.setWorkingDays("1,2,3,4,5,6,7"); old.setSundayIn(LocalTime.of(10,0)); settings.save(old);
        service.correct(org, admin, employee, LocalDate.of(2026,11,22), new AttendanceRequests.Correction(List.of(LocalTime.of(10,0), LocalTime.of(13,0)), "AUTO", "Sunday shift"));
        var current = new AttendanceSettings(); current.setEffectiveFrom(LocalDate.of(2026,11,28)); current.setWeekdayIn(LocalTime.of(10,0)); service.saveSettings(org, current);
        var history = service.history(org, employee, LocalDate.of(2026,11,22), LocalDate.of(2026,11,28));
        var rows = (List<?>) history.get("days");
        assertEquals(0, ((AttendanceService.DayView)rows.getFirst()).result().bonusCount());
        assertEquals(5, service.dashboard(org, employee).get("bonusUsed"));
    }
    @Test void annualCounterResetsAndDoesNotClampToAllowance() {
        var start = LocalDate.of(2025,12,30); var today = LocalDate.of(2026,11,28);
        users.findById(employee).orElseThrow().setAttendanceStart(start);
        int expected = (int) LocalDate.of(2026,1,1).datesUntil(today).filter(d -> d.getDayOfWeek() != DayOfWeek.SUNDAY).count();
        assertEquals(expected, service.dashboard(org, employee).get("bonusUsed"));
        assertTrue(expected > 48);
    }

    @SuppressWarnings("unchecked")
    private Map<String, Object> teamDay(LocalDate date) {
        return ((List<Map<String, Object>>) service.team(org, date).get("employees")).getFirst();
    }

    @Test void punctualCompletedSundayWaivesOnlyOneIncidentAndIdentifiesTheDate() {
        users.findById(employee).orElseThrow().setAttendanceStart(LocalDate.of(2026,11,16));
        for (int d=16; d<=21; d++) service.correct(org, admin, employee, LocalDate.of(2026,11,d), new AttendanceRequests.Correction(List.of(LocalTime.of(9,0), LocalTime.of(18,0)), "AUTO", "Worked"));
        service.correct(org, admin, employee, LocalDate.of(2026,11,17), new AttendanceRequests.Correction(List.of(LocalTime.of(9,10), LocalTime.of(18,0)), "AUTO", "Late"));
        assertEquals(true, teamDay(LocalDate.of(2026,11,21)).get("redThisWeek"));
        service.correct(org, admin, employee, LocalDate.of(2026,11,22), new AttendanceRequests.Correction(List.of(LocalTime.of(9,0), LocalTime.of(13,0)), "AUTO", "Sunday worked"));
        var week = teamDay(LocalDate.of(2026,11,22));
        assertEquals(false, week.get("redThisWeek"));
        assertEquals(0, week.get("weeklyUsed"));
        assertEquals(1, week.get("weeklyWaived"));
        assertEquals(LocalDate.of(2026,11,17), week.get("waivedDate"));
        service.correct(org, admin, employee, LocalDate.of(2026,11,19), new AttendanceRequests.Correction(List.of(), "FULL_DAY", "Leave"));
        week = teamDay(LocalDate.of(2026,11,22));
        assertEquals(true, week.get("redThisWeek"));
        assertEquals(1, week.get("weeklyUsed"));
        assertEquals(1, week.get("weeklyRemainingIncidents"));
        service.correct(org, admin, employee, LocalDate.of(2026,11,22), new AttendanceRequests.Correction(List.of(LocalTime.of(9,1), LocalTime.of(13,0)), "AUTO", "Sunday late"));
        assertEquals(0, teamDay(LocalDate.of(2026,11,22)).get("weeklyWaived"));
        assertEquals(2, teamDay(LocalDate.of(2026,11,22)).get("weeklyUsed"));
        service.correct(org, admin, employee, LocalDate.of(2026,11,22), new AttendanceRequests.Correction(List.of(LocalTime.of(9,0)), "AUTO", "No checkout"));
        assertEquals(0, teamDay(LocalDate.of(2026,11,22)).get("weeklyWaived"));
        service.correct(org, admin, employee, LocalDate.of(2026,11,22), new AttendanceRequests.Correction(List.of(LocalTime.of(9,0), LocalTime.of(12,59)), "AUTO", "Left early"));
        assertEquals(0, teamDay(LocalDate.of(2026,11,22)).get("weeklyWaived"));
    }

    @Test void openingBalancesStayInTheirYearAndWaiverDoesNotCrossWeeks() {
        users.findById(employee).orElseThrow().setAttendanceStart(LocalDate.of(2025,12,29));
        for (var date = LocalDate.of(2025,12,29); !date.isAfter(LocalDate.of(2026,1,3)); date = date.plusDays(1))
            service.correct(org, admin, employee, date, new AttendanceRequests.Correction(List.of(LocalTime.of(9,0), LocalTime.of(18,0)), "AUTO", "Worked"));
        service.correct(org, admin, employee, LocalDate.of(2025,12,30), new AttendanceRequests.Correction(List.of(), "HALF_DAY", "Leave"));
        service.correct(org, admin, employee, LocalDate.of(2026,1,4), new AttendanceRequests.Correction(List.of(LocalTime.of(9,0), LocalTime.of(13,0)), "AUTO", "Sunday"));
        service.saveOpening(org, admin, employee, new AttendanceRequests.Opening(2025, 10, "Previous count"));
        service.saveOpening(org, admin, employee, new AttendanceRequests.Opening(2026, 3, "Current count"));
        var week = teamDay(LocalDate.of(2026,1,4));
        assertEquals(LocalDate.of(2025,12,30), week.get("waivedDate"));
        assertEquals(0, week.get("weeklyUsed"));
        assertEquals(3, week.get("yearUsed"));
        assertEquals(11, teamDay(LocalDate.of(2025,12,31)).get("yearUsed"));
        assertEquals(0, teamDay(LocalDate.of(2026,1,5)).get("weeklyWaived"));
    }
}
