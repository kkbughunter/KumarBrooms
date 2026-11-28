package com.astraval.kumarbrooms.modules.attendance;
import jakarta.persistence.*;
import lombok.Getter;
import lombok.Setter;
import java.time.*;
import java.util.*;
@Entity @Getter @Setter
@Table(name = "attendance_days", uniqueConstraints = @UniqueConstraint(columnNames = {"user_id", "work_date"}))
public class AttendanceDay {
    @Id @GeneratedValue(strategy = GenerationType.UUID) private UUID id;
    @Column(name = "org_id", nullable = false) private UUID orgId;
    @Column(name = "user_id", nullable = false) private UUID userId;
    @Column(name = "work_date", nullable = false) private LocalDate workDate;
    @ElementCollection @OrderColumn(name = "punch_order")
    @CollectionTable(name = "attendance_punches", joinColumns = @JoinColumn(name = "day_id"))
    @Column(name = "punch_time", nullable = false) private List<LocalTime> punches = new ArrayList<>();
    private String attendanceOverride = "AUTO";
    private long revision = 0;
}
