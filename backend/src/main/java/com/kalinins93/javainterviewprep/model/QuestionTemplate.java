package com.kalinins93.javainterviewprep.model;

import com.kalinins93.javainterviewprep.model.enums.Difficulty;
import jakarta.persistence.*;
import lombok.*;

@Entity @Table(name = "question_templates")
@Getter @Setter @NoArgsConstructor @AllArgsConstructor @Builder
public class QuestionTemplate {
    @Id @GeneratedValue(strategy = GenerationType.UUID)
    private String id;
    @ManyToOne(optional = false) @JoinColumn(name = "topic_id")
    private Topic topic;
    @Enumerated(EnumType.STRING) @Column(nullable = false)
    private Difficulty difficulty;
    @Column(nullable = false, length = 4000)
    private String prompt;
    @Column(length = 8000)
    private String referenceAnswer;
    @Column(length = 4000)
    private String rubric;
    @Column(nullable = false)
    private boolean active;
}
