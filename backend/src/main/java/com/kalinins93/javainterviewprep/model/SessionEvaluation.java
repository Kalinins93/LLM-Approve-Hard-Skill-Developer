package com.kalinins93.javainterviewprep.model;

import jakarta.persistence.*;
import lombok.*;
import java.time.Instant;

@Entity @Table(name = "session_evaluations")
@Getter @Setter @NoArgsConstructor @AllArgsConstructor @Builder
public class SessionEvaluation {
    @Id @GeneratedValue(strategy = GenerationType.UUID)
    private String id;
    @Column(nullable = false, unique = true) private String sessionId;
    @Column(nullable = false) private String userId; // owner
    @Column(nullable = false, length = 4000) private String summary;
    @Column(nullable = false, length = 8000) private String strengths; // JSON
    @Column(nullable = false, length = 8000) private String gaps; // JSON
    @Column(nullable = false) private Instant createdAt;
    @PrePersist void onCreate() { if (createdAt == null) createdAt = Instant.now(); }
}
