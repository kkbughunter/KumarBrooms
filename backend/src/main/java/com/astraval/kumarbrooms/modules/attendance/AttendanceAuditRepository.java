package com.astraval.kumarbrooms.modules.attendance;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.*;
import java.time.LocalDate;
public interface AttendanceAuditRepository extends JpaRepository<AttendanceAudit, UUID> {
    List<AttendanceAudit> findByOrgIdAndUserIdAndWorkDateBetweenOrderByChangedAtDesc(UUID orgId, UUID userId, LocalDate from, LocalDate to);
}
