package com.astraval.kumarbrooms.modules.attendance;

import org.springframework.data.jpa.repository.JpaRepository;
import java.util.*;

public interface AttendanceOpeningRepository extends JpaRepository<AttendanceOpening, UUID> {
    Optional<AttendanceOpening> findByUserIdAndBalanceYear(UUID userId, int year);
    List<AttendanceOpening> findByOrgIdAndBalanceYear(UUID orgId, int year);
}
