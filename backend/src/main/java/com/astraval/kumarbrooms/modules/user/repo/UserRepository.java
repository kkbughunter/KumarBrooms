package com.astraval.kumarbrooms.modules.user.repo;

import com.astraval.kumarbrooms.modules.user.entity.User;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import org.springframework.stereotype.Repository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Repository
public interface UserRepository extends JpaRepository<User, UUID> {
    boolean existsByLoginPhone(String phone);

    @Query("SELECT u FROM User u JOIN FETCH u.org WHERE u.userId = :id")
    Optional<User> findForSession(@Param("id") UUID id);

    @org.springframework.data.jpa.repository.Lock(jakarta.persistence.LockModeType.PESSIMISTIC_WRITE)
    @Query("SELECT u FROM User u WHERE u.loginPhone = :phone")
    List<User> findForPhoneLogin(@Param("phone") String phone);

    @org.springframework.data.jpa.repository.Lock(jakarta.persistence.LockModeType.PESSIMISTIC_WRITE)
    @Query("SELECT u FROM User u WHERE u.userId = :userId AND u.org.orgId = :orgId")
    Optional<User> lockEmployee(@Param("userId") UUID userId, @Param("orgId") UUID orgId);

    @org.springframework.data.jpa.repository.Lock(jakarta.persistence.LockModeType.PESSIMISTIC_WRITE)
    @Query("SELECT u FROM User u WHERE u.loginPhone = :phone AND u.org.orgId = :orgId")
    Optional<User> findForPinLogin(@Param("phone") String phone, @Param("orgId") UUID orgId);

    @Query("SELECT u FROM User u WHERE u.org.orgId = :orgId AND u.employmentType IS NOT NULL AND u.isActive = true ORDER BY u.createdAt")
    List<User> findEmployees(@Param("orgId") UUID orgId);

    /** Active and deactivated employees, for the admin's employee list. */
    @Query("SELECT u FROM User u WHERE u.org.orgId = :orgId AND u.employmentType IS NOT NULL ORDER BY u.createdAt")
    List<User> findAllEmployees(@Param("orgId") UUID orgId);

    @Query("SELECT COUNT(u) > 0 FROM User u WHERE u.org.orgId = :orgId AND u.loginPhone = :phone")
    boolean phoneExists(@Param("orgId") UUID orgId, @Param("phone") String phone);

    @Query("SELECT u FROM User u WHERE u.org.orgId = :orgId AND u.isActive = true")
    List<User> findAllByOrgId(@Param("orgId") UUID orgId);

    @Query("SELECT u FROM User u WHERE u.userId = :userId AND u.org.orgId = :orgId")
    Optional<User> findByUserIdAndOrgId(@Param("userId") UUID userId, @Param("orgId") UUID orgId);
}
