package com.kalinins93.javainterviewprep.controller;

import com.kalinins93.javainterviewprep.model.User;
import com.kalinins93.javainterviewprep.model.enums.UserStatus;
import com.kalinins93.javainterviewprep.repository.UserRepository;
import org.springframework.http.ResponseEntity;
import org.springframework.security.access.prepost.PreAuthorize;
import org.springframework.web.bind.annotation.*;
import java.util.Map;

@RestController
@RequestMapping("/api/admin")
@PreAuthorize("hasRole('ADMIN')")
public class AdminController {
    private final UserRepository userRepository;

    public AdminController(UserRepository userRepository) {
        this.userRepository = userRepository;
    }

    @GetMapping("/users")
    public ResponseEntity<?> listUsers() {
        var users = userRepository.findAll().stream().map(u ->
            Map.of("id", u.getId(), "email", u.getEmail(), "role", u.getRole().name(), "status", u.getStatus().name(), "createdAt", u.getCreatedAt().toString())
        ).toList();
        return ResponseEntity.ok(users);
    }

    @PatchMapping("/users/{id}/status")
    public ResponseEntity<?> updateStatus(@PathVariable String id, @RequestBody Map<String, String> body) {
        var userOpt = userRepository.findById(id);
        if (userOpt.isEmpty()) return ResponseEntity.notFound().build();
        User user = userOpt.get();
        try {
            user.setStatus(UserStatus.valueOf(body.getOrDefault("status", "ACTIVE").toUpperCase()));
        } catch (Exception e) {
            return ResponseEntity.badRequest().body(Map.of("error", "Invalid status"));
        }
        userRepository.save(user);
        return ResponseEntity.ok(Map.of("id", user.getId(), "email", user.getEmail(), "role", user.getRole().name(), "status", user.getStatus().name()));
    }
}
