package com.astraval.kumarbrooms.modules.attendance;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.*;
import java.time.LocalDate;
public interface AttendanceDayRepository extends JpaRepository<AttendanceDay, UUID> {
    Optional<AttendanceDay> findByUserIdAndWorkDate(UUID userId, LocalDate day);
    List<AttendanceDay> findByOrgIdAndWorkDateBetween(UUID orgId, LocalDate from, LocalDate to);
    List<AttendanceDay> findByUserIdAndWorkDateBetween(UUID userId, LocalDate from, LocalDate to);
}
