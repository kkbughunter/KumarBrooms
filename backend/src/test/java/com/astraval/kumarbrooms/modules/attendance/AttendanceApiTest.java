package com.astraval.kumarbrooms.modules.attendance;

import org.junit.jupiter.api.Test;
import org.springframework.boot.test.context.SpringBootTest;
import org.springframework.boot.test.web.server.LocalServerPort;
import tools.jackson.databind.json.JsonMapper;
import java.net.URI;
import java.net.http.*;
import java.time.LocalDate;
import java.time.ZoneId;
import java.util.*;
import static org.junit.jupiter.api.Assertions.*;

@SpringBootTest(webEnvironment = SpringBootTest.WebEnvironment.RANDOM_PORT)
@org.springframework.context.annotation.Import(AttendanceTestClock.class)
class AttendanceApiTest {
    @LocalServerPort int port;
    final HttpClient http = HttpClient.newHttpClient();
    final JsonMapper json = JsonMapper.builder().build();
    record Reply(int status, Map<String, Object> body, String cookie) {}
    @SuppressWarnings("unchecked")
    Reply call(String method, String path, Object body, String cookie) throws Exception {
        var builder = HttpRequest.newBuilder(URI.create("http://localhost:" + port + path)).header("Content-Type", "application/json");
        if (cookie != null) builder.header("Cookie", cookie);
        builder.method(method, body == null ? HttpRequest.BodyPublishers.noBody() : HttpRequest.BodyPublishers.ofString(json.writeValueAsString(body)));
        var response = http.send(builder.build(), HttpResponse.BodyHandlers.ofString());
        var cookies = response.headers().allValues("set-cookie").stream().map(s -> s.split(";", 2)[0]).toList();
        return new Reply(response.statusCode(), response.body().isBlank() ? Map.of() : json.readValue(response.body(), Map.class), String.join("; ", cookies));
    }
    @SuppressWarnings("unchecked") Map<String, Object> data(Reply reply) { return (Map<String, Object>) reply.body().get("data"); }
    Reply admin(String code) throws Exception {
        var reply = call("POST", "/api/auth/register", Map.of("orgName", "Test Team", "orgCode", code, "fullName", "Owner", "email", code + "@example.com", "password", "AdminPassword123!"), null);
        assertEquals(201, reply.status(), reply.body().toString()); return reply;
    }
    @Test void employeeLoginPunchScopeAndAuditWorkTogether() throws Exception {
        String code = "org" + UUID.randomUUID().toString().substring(0, 8);
        var admin = admin(code);
        var created = call("POST", "/api/admin/attendance/employees", Map.of("name", "Kumar", "type", "FULL_TIME", "phone", "9876543210", "pin", "012345"), admin.cookie());
        assertEquals(201, created.status(), created.body().toString());
        String id = data(created).get("id").toString();
        var login = call("POST", "/api/auth/login", Map.of("orgCode", code, "phone", "9876543210", "pin", "012345"), null);
        assertEquals(200, login.status(), login.body().toString());
        assertFalse(login.body().toString().contains("012345"));
        var dashboard = call("GET", "/api/attendance/dashboard", null, login.cookie());
        assertEquals(200, dashboard.status()); assertEquals(false, data(dashboard).get("in"));
        String punchDate = data(dashboard).get("date").toString();
        var firstPunch = Map.of("expectedIn", false, "expectedDate", punchDate, "expectedRevision", 0);
        assertEquals(200, call("POST", "/api/attendance/punch", firstPunch, login.cookie()).status());
        assertEquals(409, call("POST", "/api/attendance/punch", firstPunch, login.cookie()).status());
        assertEquals(403, call("GET", "/api/admin/attendance/settings", null, login.cookie()).status());
        var other = admin("other" + UUID.randomUUID().toString().substring(0, 8));
        String date = "2026-11-28";
        assertEquals(404, call("GET", "/api/admin/attendance/history/" + id + "?from=" + date + "&to=" + date, null, other.cookie()).status());
        var correction = Map.of("punches", List.of(), "override", "HALF_DAY", "reason", "Approved half-day leave");
        assertEquals(200, call("PUT", "/api/admin/attendance/days/" + id + "/" + date, correction, admin.cookie()).status());
        // A correction returns parity to OUT, but a replay must still be rejected.
        assertEquals(409, call("POST", "/api/attendance/punch", firstPunch, login.cookie()).status());
        var refreshed = data(call("GET", "/api/attendance/dashboard", null, login.cookie()));
        assertEquals(409, call("POST", "/api/attendance/punch", Map.of("expectedIn", false, "expectedDate", LocalDate.parse(date).minusDays(1).toString(), "expectedRevision", refreshed.getOrDefault("revision", 0)), login.cookie()).status());
        var history = call("GET", "/api/admin/attendance/history/" + id + "?from=" + date + "&to=" + date, null, admin.cookie());
        assertEquals(200, history.status()); assertTrue(history.body().toString().contains("Approved half-day leave"));
        assertEquals(1, data(call("GET", "/api/attendance/dashboard", null, login.cookie())).get("bonusUsed"));
        assertEquals(400, call("PUT", "/api/admin/attendance/days/" + id + "/" + date, Map.of("punches", List.of("11:00", "09:00"), "override", "AUTO", "reason", "Invalid order"), admin.cookie()).status());
        assertEquals(409, call("POST", "/api/admin/attendance/employees", Map.of("name", "Duplicate", "type", "PART_TIME", "phone", "9876543210", "pin", "123456"), admin.cookie()).status());
    }
    @Test void settingsValidateAndPinFailuresLockAccount() throws Exception {
        String code = "rules" + UUID.randomUUID().toString().substring(0, 8);
        var admin = admin(code);
        var settings = data(call("GET", "/api/admin/attendance/settings", null, admin.cookie()));
        settings.put("weekdayIn", "19:00");
        assertEquals(400, call("PUT", "/api/admin/attendance/settings", settings, admin.cookie()).status());
        var employee = call("POST", "/api/admin/attendance/employees", Map.of("name", "Part timer", "type", "PART_TIME", "phone", "9988776655", "pin", "654321"), admin.cookie());
        assertEquals(201, employee.status());
        for (int n = 0; n < 5; n++) assertEquals(401, call("POST", "/api/auth/login", Map.of("orgCode", code, "phone", "9988776655", "pin", "000000"), null).status());
        assertEquals(401, call("POST", "/api/auth/login", Map.of("orgCode", code, "phone", "9988776655", "pin", "654321"), null).status());
    }

    @Test void phoneOnlyLoginAdminMigrationAndRenewal() throws Exception {
        String code = "pin" + UUID.randomUUID().toString().substring(0, 8);
        var admin = admin(code);
        var setup = Map.of("email", code + "@example.com", "password", "AdminPassword123!", "phone", "9000000101", "pin", "012345");
        assertEquals(200, call("POST", "/api/auth/setup-pin", setup, null).status());
        var login = call("POST", "/api/auth/login", Map.of("phone", "9000000101", "pin", "012345"), null);
        assertEquals(200, login.status(), login.body().toString());
        assertTrue(data(login).get("roles").toString().contains("ADMIN"));
        String refreshOnly = Arrays.stream(login.cookie().split("; ")).filter(s -> s.startsWith("refreshToken=")).findFirst().orElseThrow();
        var renewed = call("POST", "/api/auth/refresh", null, refreshOnly);
        assertEquals(200, renewed.status());
        assertEquals(200, call("GET", "/api/attendance/dashboard", null, renewed.cookie()).status());
        assertEquals(401, call("POST", "/api/auth/setup-pin", setup, null).status());
        var created = call("POST", "/api/admin/attendance/employees", Map.of("name", "Phone employee", "type", "FULL_TIME", "phone", "9000000102", "pin", "123456"), login.cookie());
        assertEquals(201, created.status());
        assertEquals(200, call("POST", "/api/auth/login", Map.of("phone", "9000000102", "pin", "123456"), null).status());
        var other = admin("dup" + UUID.randomUUID().toString().substring(0, 8));
        assertEquals(409, call("POST", "/api/admin/attendance/employees", Map.of("name", "Duplicate", "type", "FULL_TIME", "phone", "9000000102", "pin", "123456"), other.cookie()).status());
    }

    @Test void openingCountsReportsAndLateHighlightAreTenantScoped() throws Exception {
        var admin = admin("report" + UUID.randomUUID().toString().substring(0, 8));
        var created = call("POST", "/api/admin/attendance/employees", Map.of("name", "Report employee", "type", "FULL_TIME", "phone", "9000000103", "pin", "123456"), admin.cookie());
        String id = data(created).get("id").toString();
        assertEquals(200, call("PUT", "/api/admin/attendance/employees/" + id + "/opening", Map.of("year", 2026, "count", 12, "reason", "Imported previous attendance"), admin.cookie()).status());
        assertEquals(200, call("PUT", "/api/admin/attendance/days/" + id + "/2026-11-28", Map.of("punches", List.of("09:30"), "override", "AUTO", "reason", "Late arrival"), admin.cookie()).status());
        var report = call("GET", "/api/admin/attendance/team?date=2026-11-28", null, admin.cookie());
        assertEquals(200, report.status(), report.body().toString());
        @SuppressWarnings("unchecked") var rows = (List<Map<String, Object>>) data(report).get("employees");
        var row = rows.getFirst();
        assertEquals(true, row.get("redThisWeek"));
        assertEquals(1, row.get("weeklyLate"));
        assertEquals(1, row.get("weeklyUsed"));
        assertEquals(13, row.get("yearUsed"));
        assertEquals(35, row.get("remaining"));
        var other = admin("scope" + UUID.randomUUID().toString().substring(0, 8));
        assertEquals(404, call("PUT", "/api/admin/attendance/employees/" + id + "/opening", Map.of("year", 2026, "count", 9, "reason", "Invalid"), other.cookie()).status());
        var history = call("GET", "/api/admin/attendance/history/" + id + "?from=2026-11-28&to=2026-11-28", null, admin.cookie());
        assertTrue(history.body().toString().contains("Imported previous attendance"));
    }

    @Test void employeeLeaveNeedsAdminApprovalAndCannotCrossOrganizations() throws Exception {
        var admin = admin("leave" + UUID.randomUUID().toString().substring(0, 8));
        var created = call("POST", "/api/admin/attendance/employees", Map.of("name", "Leave employee", "type", "FULL_TIME", "phone", "9000000104", "pin", "123456"), admin.cookie());
        String employeeId = data(created).get("id").toString();
        var login = call("POST", "/api/auth/login", Map.of("phone", "9000000104", "pin", "123456"), null);
        var request = Map.of("date", "2026-11-28", "type", "HALF_DAY", "reason", "Family event");
        var submitted = call("POST", "/api/attendance/leave-requests", request, login.cookie());
        assertEquals(201, submitted.status(), submitted.body().toString());
        String id = data(submitted).get("id").toString();
        assertEquals(0, data(call("GET", "/api/attendance/dashboard", null, login.cookie())).get("bonusUsed"));
        assertEquals(409, call("POST", "/api/attendance/leave-requests", request, login.cookie()).status());
        var decision = Map.of("status", "APPROVED", "reason", "Approved by owner");
        assertEquals(403, call("PUT", "/api/admin/attendance/leave-requests/" + id, decision, login.cookie()).status());
        var other = admin("lscope" + UUID.randomUUID().toString().substring(0, 8));
        assertEquals(404, call("PUT", "/api/admin/attendance/leave-requests/" + id, decision, other.cookie()).status());
        assertEquals(200, call("PUT", "/api/admin/attendance/leave-requests/" + id, decision, admin.cookie()).status());
        assertEquals(409, call("PUT", "/api/admin/attendance/leave-requests/" + id, decision, admin.cookie()).status());
        assertEquals(1, data(call("GET", "/api/attendance/dashboard", null, login.cookie())).get("bonusUsed"));
        var future = call("POST", "/api/attendance/leave-requests", Map.of("date", "2026-11-30", "type", "FULL_DAY", "reason", "Travel"), login.cookie());
        assertEquals(201, future.status());
        assertEquals(200, call("PUT", "/api/admin/attendance/leave-requests/" + data(future).get("id"), decision, admin.cookie()).status());
        assertEquals(1, data(call("GET", "/api/attendance/dashboard", null, login.cookie())).get("bonusUsed"));
        assertEquals(200, call("GET", "/api/attendance/leave-requests", null, login.cookie()).status());
        assertEquals(400, call("POST", "/api/attendance/leave-requests", Map.of("date", "2026-11-29", "type", "FULL_DAY", "reason", "Off day"), login.cookie()).status());
        var history = call("GET", "/api/admin/attendance/history/" + employeeId + "?from=2026-11-28&to=2026-11-28", null, admin.cookie());
        assertTrue(history.body().toString().contains("Approved by owner"));
    }
    @Test void resettingPinRevokesRememberedAccessAndRefreshTokens() throws Exception {
        var admin = admin("reset" + UUID.randomUUID().toString().substring(0, 8));
        var created = call("POST", "/api/admin/attendance/employees", Map.of("name", "Reset employee", "type", "FULL_TIME", "phone", "9000000105", "pin", "123456"), admin.cookie());
        String id = data(created).get("id").toString();
        var oldLogin = call("POST", "/api/auth/login", Map.of("phone", "9000000105", "pin", "123456"), null);
        assertEquals(200, oldLogin.status());
        assertEquals(200, call("PUT", "/api/admin/attendance/employees/" + id + "/pin", Map.of("pin", "012345"), admin.cookie()).status());
        assertEquals(401, call("POST", "/api/auth/refresh", null, oldLogin.cookie()).status());
        assertTrue(Set.of(401, 403).contains(call("GET", "/api/attendance/dashboard", null, oldLogin.cookie()).status()));
        assertEquals(401, call("POST", "/api/auth/login", Map.of("phone", "9000000105", "pin", "123456"), null).status());
        assertEquals(200, call("POST", "/api/auth/login", Map.of("phone", "9000000105", "pin", "012345"), null).status());
    }

    @SuppressWarnings("unchecked")
    @Test void adminViewsEmployeeHomeAndTeamPunchTimesWithoutCrossingOrganizations() throws Exception {
        String code = "view" + UUID.randomUUID().toString().substring(0, 8);
        var admin = admin(code);
        var created = call("POST", "/api/admin/attendance/employees", Map.of("name", "Meena", "type", "FULL_TIME", "phone", "9123456780", "pin", "112233"), admin.cookie());
        assertEquals(201, created.status(), created.body().toString());
        String id = data(created).get("id").toString();
        var login = call("POST", "/api/auth/login", Map.of("orgCode", code, "phone", "9123456780", "pin", "112233"), null);
        assertEquals(200, login.status(), login.body().toString());
        String punchDate = data(call("GET", "/api/attendance/dashboard", null, login.cookie())).get("date").toString();
        assertEquals(200, call("POST", "/api/attendance/punch", Map.of("expectedIn", false, "expectedDate", punchDate, "expectedRevision", 0), login.cookie()).status());

        var home = call("GET", "/api/admin/attendance/employees/" + id + "/dashboard", null, admin.cookie());
        assertEquals(200, home.status(), home.body().toString());
        var homeData = data(home);
        assertEquals(true, homeData.get("in"));
        assertEquals(1, ((List<?>) ((Map<?, ?>) homeData.get("today")).get("punches")).size());
        var meInTeam = ((List<Map<String, Object>>) homeData.get("employees")).stream()
                .filter(e -> id.equals(e.get("id").toString())).findFirst().orElseThrow();
        assertEquals(1, ((List<?>) meInTeam.get("punches")).size());

        assertEquals(403, call("GET", "/api/admin/attendance/employees/" + id + "/dashboard", null, login.cookie()).status());
        var other = admin("other" + UUID.randomUUID().toString().substring(0, 8));
        assertEquals(404, call("GET", "/api/admin/attendance/employees/" + id + "/dashboard", null, other.cookie()).status());
    }

    @Test void employeeSeesWeekDetailForEveryoneInTheirOrganization() throws Exception {
        String code = "week" + UUID.randomUUID().toString().substring(0, 8);
        var admin = admin(code);
        assertEquals(201, call("POST", "/api/admin/attendance/employees", Map.of("name", "Lakshmi", "type", "FULL_TIME", "phone", "9123456781", "pin", "112233"), admin.cookie()).status());
        var login = call("POST", "/api/auth/login", Map.of("orgCode", code, "phone", "9123456781", "pin", "112233"), null);
        assertEquals(200, login.status(), login.body().toString());

        var week = call("GET", "/api/attendance/week", null, login.cookie());
        assertEquals(200, week.status(), week.body().toString());
        var weekData = data(week);
        assertEquals(true, weekData.get("currentWeek"));
        var people = (List<Map<String, Object>>) weekData.get("employees");
        assertEquals(1, people.size());
        assertEquals("Lakshmi", people.getFirst().get("name"));
        // Days before the employee start date are left out, so a new employee has fewer than seven days.
        assertEquals(true, ((List<?>) people.getFirst().get("days")).size() <= 7);
        assertEquals(true, !((List<?>) people.getFirst().get("days")).isEmpty());

        var future = "2030-01-07";
        assertEquals(400, call("GET", "/api/attendance/week?date=" + future, null, login.cookie()).status());

        var year = call("GET", "/api/attendance/year-summary?year=2026", null, login.cookie());
        assertEquals(200, year.status(), year.body().toString());
        assertEquals(0, data(year).get("lateCount"));
        assertEquals(400, call("GET", "/api/attendance/year-summary?year=2030", null, login.cookie()).status());
    }

    @Test void deactivatedEmployeeCannotSignInOrAppearInTeamUntilReactivated() throws Exception {
        String code = "deact" + UUID.randomUUID().toString().substring(0, 8);
        var admin = admin(code);
        var created = call("POST", "/api/admin/attendance/employees", Map.of("name", "Suresh", "type", "FULL_TIME", "phone", "9123456782", "pin", "112233"), admin.cookie());
        assertEquals(201, created.status(), created.body().toString());
        String id = data(created).get("id").toString();
        var login = call("POST", "/api/auth/login", Map.of("orgCode", code, "phone", "9123456782", "pin", "112233"), null);
        assertEquals(200, login.status(), login.body().toString());
        String day = data(call("GET", "/api/attendance/dashboard", null, login.cookie())).get("date").toString();

        assertEquals(200, call("PUT", "/api/admin/attendance/employees/" + id + "/active", Map.of("active", false), admin.cookie()).status());
        var listed = (List<Map<String, Object>>) call("GET", "/api/admin/attendance/employees", null, admin.cookie()).body().get("data");
        assertEquals(false, listed.stream().filter(e -> id.equals(e.get("id").toString())).findFirst().orElseThrow().get("active"));
        assertNotEquals(200, call("POST", "/api/auth/login", Map.of("orgCode", code, "phone", "9123456782", "pin", "112233"), null).status());
        var team = (List<Map<String, Object>>) data(call("GET", "/api/admin/attendance/team?date=" + day, null, admin.cookie())).get("employees");
        assertEquals(false, team.stream().anyMatch(e -> id.equals(e.get("id").toString())));

        assertEquals(200, call("PUT", "/api/admin/attendance/employees/" + id + "/active", Map.of("active", true), admin.cookie()).status());
        assertEquals(200, call("POST", "/api/auth/login", Map.of("orgCode", code, "phone", "9123456782", "pin", "112233"), null).status());
    }
}
