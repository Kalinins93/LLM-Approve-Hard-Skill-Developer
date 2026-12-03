package com.kalinins93.javainterviewprep.model;

import com.kalinins93.javainterviewprep.model.enums.ReinforcementStatus;
import com.kalinins93.javainterviewprep.model.enums.ReinforcementType;
import jakarta.persistence.*;
import lombok.*;
import java.time.Instant;

@Entity @Table(name = "reinforcement_items")
@Getter @Setter @NoArgsConstructor @AllArgsConstructor @Builder
public class ReinforcementItem {
    @Id @GeneratedValue(strategy = GenerationType.UUID)
    private String id;
    @Column(nullable = false) private String userId; // owner
    @Column(nullable = false) private String sessionId;
    @Column(nullable = false) private String problemAreaId;
    @Enumerated(EnumType.STRING) @Column(nullable = false) private ReinforcementType type;
    @Enumerated(EnumType.STRING) @Column(nullable = false) private ReinforcementStatus status;
    @Column(nullable = false) private String title;
    @Column(nullable = false, length = 12000) private String content; // JSON
    @Column(nullable = false) private Instant createdAt;
    private Instant completedAt;
    @PrePersist void onCreate() { if (createdAt == null) createdAt = Instant.now(); if (status == null) status = ReinforcementStatus.PENDING; }
}
