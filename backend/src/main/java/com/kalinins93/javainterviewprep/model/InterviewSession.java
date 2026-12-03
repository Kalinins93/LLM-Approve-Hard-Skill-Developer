package com.kalinins93.javainterviewprep.model;

import com.kalinins93.javainterviewprep.model.enums.Difficulty;
import com.kalinins93.javainterviewprep.model.enums.InterviewStatus;
import jakarta.persistence.*;
import lombok.*;
import java.time.Instant;

@Entity @Table(name = "interview_sessions")
@Getter @Setter @NoArgsConstructor @AllArgsConstructor @Builder
public class InterviewSession {
    @Id @GeneratedValue(strategy = GenerationType.UUID)
    private String id;
    @Column(nullable = false)
    private String userId; // owner
    @Enumerated(EnumType.STRING) @Column(nullable = false)
    private InterviewStatus status;
    @Enumerated(EnumType.STRING) @Column(nullable = false)
    private Difficulty level;
    @Column(nullable = false)
    private Instant startedAt;
    private Instant completedAt;
    private Integer overallScore;

    @PrePersist void onCreate() { if (startedAt == null) startedAt = Instant.now(); if (status == null) status = InterviewStatus.IN_PROGRESS; }
}
