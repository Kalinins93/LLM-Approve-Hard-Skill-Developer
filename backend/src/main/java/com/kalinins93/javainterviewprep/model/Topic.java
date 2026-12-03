package com.kalinins93.javainterviewprep.model;

import jakarta.persistence.*;
import lombok.*;

@Entity @Table(name = "topics")
@Getter @Setter @NoArgsConstructor @AllArgsConstructor @Builder
public class Topic {
    @Id @GeneratedValue(strategy = GenerationType.UUID)
    private String id;
    @Column(nullable = false, unique = true)
    private String name;
    @Column(length = 2000)
    private String description;
}
