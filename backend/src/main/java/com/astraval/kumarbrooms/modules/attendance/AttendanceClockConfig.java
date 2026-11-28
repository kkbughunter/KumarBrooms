package com.astraval.kumarbrooms.modules.attendance;
import java.time.Clock;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
@Configuration
public class AttendanceClockConfig {
    @Bean Clock attendanceClock() { return Clock.system(AttendanceService.ZONE); }
}
