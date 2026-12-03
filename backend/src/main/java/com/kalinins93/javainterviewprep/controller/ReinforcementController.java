package com.kalinins93.javainterviewprep.controller;

import com.kalinins93.javainterviewprep.model.enums.ReinforcementStatus;
import com.kalinins93.javainterviewprep.repository.ReinforcementItemRepository;
import com.kalinins93.javainterviewprep.repository.UserRepository;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;
import java.time.Instant;
import java.util.Map;

@RestController
@RequestMapping("/api/reinforcement")
public class ReinforcementController {
    private final ReinforcementItemRepository repo;
    private final UserRepository userRepo;

    public ReinforcementController(ReinforcementItemRepository repo, UserRepository userRepo) {
        this.repo = repo; this.userRepo = userRepo;
    }

    private ResponseEntity<?> forbiddenIfAdmin(Authentication auth) {
        if (auth == null) return ResponseEntity.status(401).body(Map.of("error", "Unauthorized"));
        var user = userRepo.findById((String) auth.getPrincipal()).orElse(null);
        if (user == null) return ResponseEntity.status(401).body(Map.of("error", "Unauthorized"));
        if ("ADMIN".equals(user.getRole().name())) return ResponseEntity.status(403).body(Map.of("error", "Admin access to user learning data is forbidden"));
        return null;
    }

    @GetMapping
    public ResponseEntity<?> list(Authentication auth) {
        var denied = forbiddenIfAdmin(auth); if (denied != null) return denied;
        String userId = (String) auth.getPrincipal();
        var items = repo.findByUserIdOrderByStatusAscCreatedAtDesc(userId).stream().map(i ->
                Map.of(
                        "id", i.getId(),
                        "title", i.getTitle(),
                        "type", i.getType().name(),
                        "status", i.getStatus().name(),
                        "content", i.getContent(),
                        "problemAreaId", i.getProblemAreaId()
                )
        ).toList();
        return ResponseEntity.ok(items);
    }

    @GetMapping("/{id}")
    public ResponseEntity<?> detail(Authentication auth, @PathVariable String id) {
        var denied = forbiddenIfAdmin(auth); if (denied != null) return denied;
        String userId = (String) auth.getPrincipal();
        var itemOpt = repo.findByIdAndUserId(id, userId);
        if (itemOpt.isEmpty()) return ResponseEntity.status(404).body(Map.of("error", "Not found"));
        var item = itemOpt.get();
        var related = repo.findByProblemAreaIdAndUserIdOrderByCreatedAtAsc(item.getProblemAreaId(), userId).stream().map(i ->
                Map.of(
                        "id", i.getId(),
                        "title", i.getTitle(),
                        "type", i.getType().name(),
                        "status", i.getStatus().name(),
                        "content", i.getContent(),
                        "problemAreaId", i.getProblemAreaId()
                )
        ).toList();
        return ResponseEntity.ok(Map.of(
                "item", Map.of(
                        "id", item.getId(),
                        "title", item.getTitle(),
                        "type", item.getType().name(),
                        "status", item.getStatus().name(),
                        "content", item.getContent(),
                        "problemAreaId", item.getProblemAreaId()
                ),
                "related", related
        ));
    }

    @PostMapping("/{id}/complete")
    public ResponseEntity<?> complete(Authentication auth, @PathVariable String id) {
        var denied = forbiddenIfAdmin(auth); if (denied != null) return denied;
        String userId = (String) auth.getPrincipal();
        var itemOpt = repo.findByIdAndUserId(id, userId);
        if (itemOpt.isEmpty()) return ResponseEntity.status(404).body(Map.of("error", "Not found"));
        var item = itemOpt.get();
        item.setStatus(ReinforcementStatus.COMPLETED);
        item.setCompletedAt(Instant.now());
        repo.save(item);
        return ResponseEntity.ok(Map.of("id", item.getId(), "status", item.getStatus().name()));
    }
}
