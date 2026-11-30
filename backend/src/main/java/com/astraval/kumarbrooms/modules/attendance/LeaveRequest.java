package com.astraval.kumarbrooms.modules.attendance;

import jakarta.persistence.*;
import lombok.*;
import java.time.*;
import java.util.UUID;

@Entity @Getter @Setter @NoArgsConstructor
public class LeaveRequest {
    @Id @GeneratedValue(strategy = GenerationType.UUID) private UUID id;
    @Column(nullable=false) private UUID orgId;
    @Column(nullable=false) private UUID userId;
    @Column(nullable=false) private LocalDate workDate;
    @Column(nullable=false) private String leaveType;
    @Column(nullable=false, length=500) private String reason;
    @Column(nullable=false) private String status = "PENDING";
    @Column(nullable=false) private Instant requestedAt;
    private UUID decidedBy;
    private Instant decidedAt;
    @Column(length=500) private String decisionReason;
}
