package com.kalinins93.javainterviewprep.repository;

import com.kalinins93.javainterviewprep.model.SessionEvaluation;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.Optional;

public interface SessionEvaluationRepository extends JpaRepository<SessionEvaluation, String> {
    Optional<SessionEvaluation> findBySessionId(String sessionId);
}
