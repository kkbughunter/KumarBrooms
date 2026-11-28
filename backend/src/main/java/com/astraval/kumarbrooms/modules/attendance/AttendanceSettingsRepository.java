package com.astraval.kumarbrooms.modules.attendance;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.*;
import java.time.LocalDate;
public interface AttendanceSettingsRepository extends JpaRepository<AttendanceSettings, UUID> {
    List<AttendanceSettings> findByOrgIdOrderByEffectiveFromAsc(UUID orgId);
    Optional<AttendanceSettings> findByOrgIdAndEffectiveFrom(UUID orgId, LocalDate date);
}
