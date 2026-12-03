package com.kalinins93.javainterviewprep.model;

import jakarta.persistence.*;
import lombok.*;
import java.time.Instant;

@Entity @Table(name = "session_answers")
@Getter @Setter @NoArgsConstructor @AllArgsConstructor @Builder
public class SessionAnswer {
    @Id @GeneratedValue(strategy = GenerationType.UUID)
    private String id;
    @Column(nullable = false) private String sessionId;
    @Column(nullable = false) private String userId; // owner
    @Column(nullable = false) private String questionId;
    @Column(nullable = false, length = 12000) private String answerText;
    private Integer score;
    @Column(length = 12000) private String feedback; // JSON
    @Column(nullable = false) private Instant createdAt;
    @PrePersist void onCreate() { if (createdAt == null) createdAt = Instant.now(); }
}
