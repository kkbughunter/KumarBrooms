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
}
