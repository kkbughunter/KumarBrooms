package com.astraval.kumarbrooms.modules.user.entity;

import com.astraval.kumarbrooms.common.BaseAuditEntity;
import com.astraval.kumarbrooms.modules.organization.entity.Organization;
import jakarta.persistence.*;
import lombok.*;

import java.util.UUID;

@Entity
@Table(name = "users", uniqueConstraints = @UniqueConstraint(columnNames = {"org_id", "login_phone"}))
@Getter
@Setter
@NoArgsConstructor
@AllArgsConstructor
public class User extends BaseAuditEntity {

    @Id
    @GeneratedValue(strategy = GenerationType.UUID)
    @Column(name = "user_id", updatable = false, nullable = false)
    private UUID userId;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "org_id", nullable = false)
    private Organization org;

    @Column(name = "password_hash", nullable = false)
    private String passwordHash;

    @Column(name = "login_phone", length = 15)
    private String loginPhone;
    private String employmentType;
    private java.time.LocalDate attendanceStart;
    private Integer failedPinAttempts = 0;
    private java.time.LocalDateTime pinLockedUntil;
    // Null preserves existing sessions on upgrade; changing credentials rotates this value.
    private String sessionVersion;

    @ManyToOne(fetch = FetchType.LAZY)
    @JoinColumn(name = "parent_user_id")
    private User parentUser;
}
