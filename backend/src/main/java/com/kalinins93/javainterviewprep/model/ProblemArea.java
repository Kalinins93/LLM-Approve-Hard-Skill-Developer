package com.kalinins93.javainterviewprep.model;

import com.kalinins93.javainterviewprep.model.enums.ProblemSeverity;
import jakarta.persistence.*;
import lombok.*;
import java.time.Instant;

@Entity @Table(name = "problem_areas")
@Getter @Setter @NoArgsConstructor @AllArgsConstructor @Builder
public class ProblemArea {
    @Id @GeneratedValue(strategy = GenerationType.UUID)
    private String id;
    @Column(nullable = false) private String sessionId;
    @Column(nullable = false) private String userId; // owner
    private String topicId;
    @Column(nullable = false, length = 4000) private String question;
    @Enumerated(EnumType.STRING) @Column(nullable = false) private ProblemSeverity severity;
    @Column(nullable = false, length = 4000) private String reason;
    @Column(nullable = false) private Instant createdAt;
    @PrePersist void onCreate() { if (createdAt == null) createdAt = Instant.now(); if (severity == null) severity = ProblemSeverity.MEDIUM; }
}
