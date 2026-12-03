package com.kalinins93.javainterviewprep.controller;

import com.kalinins93.javainterviewprep.model.enums.ReinforcementStatus;
import com.kalinins93.javainterviewprep.repository.*;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;
import java.util.Map;

@RestController
@RequestMapping("/api/stats")
public class StatsController {
    private final UserKnowledgeStatRepository statRepo;
    private final InterviewSessionRepository sessionRepo;
    private final ProblemAreaRepository problemRepo;
    private final ReinforcementItemRepository reinforcementRepo;
    private final TopicRepository topicRepo;
    private final UserRepository userRepo;

    public StatsController(UserKnowledgeStatRepository statRepo, InterviewSessionRepository sessionRepo, ProblemAreaRepository problemRepo, ReinforcementItemRepository reinforcementRepo, TopicRepository topicRepo, UserRepository userRepo) {
        this.statRepo = statRepo; this.sessionRepo = sessionRepo; this.problemRepo = problemRepo; this.reinforcementRepo = reinforcementRepo; this.topicRepo = topicRepo; this.userRepo = userRepo;
    }

    @GetMapping
    public ResponseEntity<?> myStats(Authentication auth) {
        if (auth == null) return ResponseEntity.status(401).body(Map.of("error", "Unauthorized"));
        var user = userRepo.findById((String) auth.getPrincipal()).orElse(null);
        if (user == null) return ResponseEntity.status(401).body(Map.of("error", "Unauthorized"));
        if ("ADMIN".equals(user.getRole().name())) return ResponseEntity.status(403).body(Map.of("error", "Admin access to user learning data is forbidden"));

        String userId = user.getId();
        var stats = statRepo.findByUserIdOrderByUpdatedAtDesc(userId).stream().map(s -> {
            var topic = topicRepo.findById(s.getTopicId()).orElse(null);
            return Map.of("topic", topic != null ? Map.of("id", topic.getId(), "name", topic.getName()) : Map.of("id", s.getTopicId()), "level", s.getLevel(), "attempts", s.getAttempts(), "correct", s.getCorrect());
        }).toList();
        var sessions = sessionRepo.findByUserIdOrderByStartedAtDesc(userId).stream().limit(10).map(s ->
            Map.of("id", s.getId(), "status", s.getStatus().name(), "level", s.getLevel().name(), "startedAt", s.getStartedAt().toString(), "overallScore", s.getOverallScore() == null ? "" : s.getOverallScore())
        ).toList();
        long problemCount = problemRepo.countByUserId(userId);
        long reinforcementPending = reinforcementRepo.countByUserIdAndStatus(userId, ReinforcementStatus.PENDING);
        var scored = sessionRepo.findByUserIdOrderByStartedAtDesc(userId).stream().filter(s -> s.getOverallScore() != null).toList();
        Integer avg = scored.isEmpty() ? null : (int) Math.round(scored.stream().mapToInt(s -> s.getOverallScore()).average().orElse(0));

        return ResponseEntity.ok(Map.of(
                "stats", stats,
                "recentSessions", sessions,
                "summary", Map.of("trackedTopics", stats.size(), "problemCount", problemCount, "reinforcementPending", reinforcementPending, "averageScore", avg == null ? "" : avg)
        ));
    }
}
