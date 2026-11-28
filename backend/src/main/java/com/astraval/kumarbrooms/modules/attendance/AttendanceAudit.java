package com.astraval.kumarbrooms.modules.attendance;
import jakarta.persistence.*;
import lombok.Getter;
import lombok.Setter;
import java.time.*;
import java.util.UUID;
@Entity @Getter @Setter
public class AttendanceAudit {
    @Id @GeneratedValue(strategy = GenerationType.UUID) private UUID id;
    private UUID orgId;
    private UUID userId;
    private LocalDate workDate;
    private UUID actorId;
    private Instant changedAt;
    @Column(length = 500) private String reason;
    @Column(length = 8000) private String beforeValue;
    @Column(length = 8000) private String afterValue;
}
