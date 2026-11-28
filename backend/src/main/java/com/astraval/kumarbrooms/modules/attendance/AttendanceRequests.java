package com.astraval.kumarbrooms.modules.attendance;
import jakarta.validation.constraints.*;
import java.time.LocalTime;
import java.util.List;
public final class AttendanceRequests {
    private AttendanceRequests() {}
    public record Employee(@NotBlank @Size(max=150) String name,
                           @NotNull @Pattern(regexp="FULL_TIME|PART_TIME") String type,
                           @NotNull @Pattern(regexp="[0-9]{10,15}") String phone,
                           @NotNull @Pattern(regexp="[0-9]{6}") String pin) {}
    public record Pin(@NotNull @Pattern(regexp="[0-9]{6}") String pin) {}
    public record Punch(@NotNull Boolean expectedIn, @NotNull java.time.LocalDate expectedDate, @NotNull @Min(0) Long expectedRevision) {}
    public record Correction(@NotNull @Size(max=100) List<@NotNull LocalTime> punches,
                             @NotNull @Pattern(regexp="AUTO|PRESENT|HALF_DAY|FULL_DAY") String override,
                             @NotBlank @Size(max=500) String reason) {}
}
