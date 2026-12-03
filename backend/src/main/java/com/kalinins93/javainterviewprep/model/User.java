package com.kalinins93.javainterviewprep.model;

import com.kalinins93.javainterviewprep.model.enums.Role;
import com.kalinins93.javainterviewprep.model.enums.UserStatus;
import jakarta.persistence.*;
import lombok.*;
import java.time.Instant;

@Entity @Table(name = "users")
@Getter @Setter @NoArgsConstructor @AllArgsConstructor @Builder
public class User {
    @Id @GeneratedValue(strategy = GenerationType.UUID)
    private String id;
    @Column(nullable = false, unique = true)
    private String email;
    @Column(nullable = false)
    private String passwordHash;
    @Enumerated(EnumType.STRING) @Column(nullable = false)
    private Role role;
    @Enumerated(EnumType.STRING) @Column(nullable = false)
    private UserStatus status;
    @Column(nullable = false)
    private Instant createdAt;
    @Column(nullable = false)
    private Instant updatedAt;

    @PrePersist void onCreate() { createdAt = Instant.now(); updatedAt = createdAt; if (status == null) status = UserStatus.ACTIVE; }
    @PreUpdate void onUpdate() { updatedAt = Instant.now(); }
}
