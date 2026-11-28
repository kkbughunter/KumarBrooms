package com.astraval.kumarbrooms.modules.attendance;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Primary;
import java.time.*;
@TestConfiguration
public class AttendanceTestClock {
    @Bean @Primary Clock testClock() { return Clock.fixed(Instant.parse("2026-11-28T04:30:00Z"), ZoneId.of("Asia/Kolkata")); }
}
