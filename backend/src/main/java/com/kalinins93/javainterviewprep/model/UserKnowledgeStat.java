package com.kalinins93.javainterviewprep.model;

import jakarta.persistence.*;
import lombok.*;
import java.time.Instant;

@Entity @Table(name = "user_knowledge_stats", uniqueConstraints = @UniqueConstraint(columnNames = {"userId", "topicId"}))
@Getter @Setter @NoArgsConstructor @AllArgsConstructor @Builder
public class UserKnowledgeStat {
    @Id @GeneratedValue(strategy = GenerationType.UUID)
    private String id;
    @Column(nullable = false) private String userId; // owner
    @Column(nullable = false) private String topicId;
    @Column(nullable = false) private int level; // 0-100
    @Column(nullable = false) private int attempts;
    @Column(nullable = false) private int correct;
    @Column(nullable = false) private Instant updatedAt;
    @PrePersist @PreUpdate void touch() { updatedAt = Instant.now(); }
}
