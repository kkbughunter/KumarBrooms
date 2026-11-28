package com.astraval.kumarbrooms.modules.attendance;

import jakarta.persistence.*;
import jakarta.validation.constraints.*;
import lombok.Getter;
import lombok.Setter;
import java.time.*;
import java.util.UUID;

@Entity @Getter @Setter
@Table(name = "attendance_settings", uniqueConstraints = @UniqueConstraint(columnNames = {"org_id", "effective_from"}))
public class AttendanceSettings {
    @Id @GeneratedValue(strategy = GenerationType.UUID) private UUID id;
    @Column(name = "org_id", nullable = false) private UUID orgId;
    @NotNull @Column(name = "effective_from", nullable = false) private LocalDate effectiveFrom;
    @NotBlank @Pattern(regexp = "[1-7](,[1-7]){0,6}") private String workingDays = "1,2,3,4,5,6";
    @Min(1) @Max(7) private int weekStart = 1;
    @Min(1) @Max(366) private int annualAllowance = 48;
    @NotNull private LocalTime weekdayIn = LocalTime.of(9, 0);
    @NotNull private LocalTime weekdayOut = LocalTime.of(18, 0);
    @NotNull private LocalTime weekdayLunchStart = LocalTime.of(12, 30);
    @NotNull private LocalTime weekdayLunchEnd = LocalTime.of(15, 0);
    @Min(0) @Max(720) private int weekdayLunchMinutes = 60;
    @Min(0) @Max(720) private int weekdayPermissionMinutes = 60;
    @NotNull private LocalTime sundayIn = LocalTime.of(9, 0);
    @NotNull private LocalTime sundayOut = LocalTime.of(13, 0);
    @NotNull private LocalTime sundayLunchStart = LocalTime.of(11, 0);
    @NotNull private LocalTime sundayLunchEnd = LocalTime.of(12, 30);
    @Min(0) @Max(720) private int sundayLunchMinutes = 30;
    @Min(0) @Max(720) private int sundayPermissionMinutes = 30;

    public AttendanceRules.Rule rule(LocalDate day) {
        boolean working = java.util.Arrays.asList(workingDays.split(",")).contains("" + day.getDayOfWeek().getValue());
        return day.getDayOfWeek() == DayOfWeek.SUNDAY
                ? new AttendanceRules.Rule(working, sundayIn, sundayOut, sundayLunchStart, sundayLunchEnd, sundayLunchMinutes, sundayPermissionMinutes)
                : new AttendanceRules.Rule(working, weekdayIn, weekdayOut, weekdayLunchStart, weekdayLunchEnd, weekdayLunchMinutes, weekdayPermissionMinutes);
    }
    public void validateSchedule() {
        validate(weekdayIn, weekdayOut, weekdayLunchStart, weekdayLunchEnd, weekdayLunchMinutes);
        validate(sundayIn, sundayOut, sundayLunchStart, sundayLunchEnd, sundayLunchMinutes);
        if (java.util.Arrays.stream(workingDays.split(",")).distinct().count() != workingDays.split(",").length)
            throw new IllegalArgumentException("Working days must be unique");
    }
    private void validate(LocalTime in, LocalTime out, LocalTime start, LocalTime end, int minutes) {
        if (in == null || out == null || start == null || end == null || !in.isBefore(out) || !start.isBefore(end)
                || start.isBefore(in) || end.isAfter(out) || minutes > Duration.between(start, end).toMinutes())
            throw new IllegalArgumentException("Use a same-day shift with a lunch window inside it and a lunch duration no longer than that window");
    }
}
