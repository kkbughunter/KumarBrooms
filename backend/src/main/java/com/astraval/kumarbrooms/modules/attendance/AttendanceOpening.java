package com.astraval.kumarbrooms.modules.attendance;

import jakarta.persistence.*;
import lombok.*;
import java.util.UUID;

@Entity @Getter @Setter @NoArgsConstructor
@Table(uniqueConstraints = @UniqueConstraint(columnNames = {"userId", "balanceYear"}))
public class AttendanceOpening {
    @Id @GeneratedValue(strategy = GenerationType.UUID) private UUID id;
    @Column(nullable = false) private UUID orgId;
    @Column(nullable = false) private UUID userId;
    @Column(nullable = false) private int balanceYear;
    @Column(nullable = false) private int usedCount;
}
