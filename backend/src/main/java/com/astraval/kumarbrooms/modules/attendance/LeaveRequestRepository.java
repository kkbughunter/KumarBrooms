package com.astraval.kumarbrooms.modules.attendance;

import org.springframework.data.jpa.repository.*;
import org.springframework.data.repository.query.Param;
import java.time.LocalDate;
import java.util.*;

public interface LeaveRequestRepository extends JpaRepository<LeaveRequest, UUID> {
    List<LeaveRequest> findByOrgIdOrderByRequestedAtDesc(UUID orgId);
    List<LeaveRequest> findByOrgIdAndUserIdOrderByRequestedAtDesc(UUID orgId, UUID userId);
    boolean existsByUserIdAndWorkDateAndStatusIn(UUID userId, LocalDate date, Collection<String> statuses);
    @Lock(jakarta.persistence.LockModeType.PESSIMISTIC_WRITE)
    @Query("select r from LeaveRequest r where r.id = :id and r.orgId = :orgId")
    Optional<LeaveRequest> lockRequest(@Param("id") UUID id, @Param("orgId") UUID orgId);
}
