package com.kalinins93.javainterviewprep.model;

import jakarta.persistence.*;
import lombok.*;
import java.time.Instant;

@Entity @Table(name = "code_submissions")
@Getter @Setter @NoArgsConstructor @AllArgsConstructor @Builder
public class CodeSubmission {
    @Id @GeneratedValue(strategy = GenerationType.UUID)
    private String id;
    @Column(nullable = false) private String sessionId;
    @Column(nullable = false) private String userId; // owner
    @Column(nullable = false) private String taskId;
    @Column(nullable = false, length = 20000) private String code;
    @Column(nullable = false) private String language;
    @Column(length = 12000) private String result;
    private Integer score;
    @Column(length = 12000) private String feedback;
    @Column(nullable = false) private Instant createdAt;
    @PrePersist void onCreate() { if (createdAt == null) createdAt = Instant.now(); if (language == null) language = "java"; }
}
