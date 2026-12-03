package com.kalinins93.javainterviewprep.model;

import com.kalinins93.javainterviewprep.model.enums.Difficulty;
import jakarta.persistence.*;
import lombok.*;

@Entity @Table(name = "coding_tasks")
@Getter @Setter @NoArgsConstructor @AllArgsConstructor @Builder
public class CodingTask {
    @Id @GeneratedValue(strategy = GenerationType.UUID)
    private String id;
    @ManyToOne(optional = false) @JoinColumn(name = "topic_id")
    private Topic topic;
    @Enumerated(EnumType.STRING) @Column(nullable = false)
    private Difficulty difficulty;
    @Column(nullable = false)
    private String title;
    @Column(nullable = false, length = 8000)
    private String description;
    @Column(nullable = false, length = 8000)
    private String starterCode;
    @Column(nullable = false, length = 8000)
    private String testCases; // JSON
    @Column(nullable = false)
    private boolean active;
}
