package com.kalinins93.javainterviewprep.repository;

import com.kalinins93.javainterviewprep.model.InterviewSession;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;
import java.util.Optional;

public interface InterviewSessionRepository extends JpaRepository<InterviewSession, String> {
    List<InterviewSession> findByUserIdOrderByStartedAtDesc(String userId);
    Optional<InterviewSession> findByIdAndUserId(String id, String userId);
}
