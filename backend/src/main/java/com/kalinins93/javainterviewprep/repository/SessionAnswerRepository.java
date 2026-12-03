package com.kalinins93.javainterviewprep.repository;

import com.kalinins93.javainterviewprep.model.SessionAnswer;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;

public interface SessionAnswerRepository extends JpaRepository<SessionAnswer, String> {
    List<SessionAnswer> findBySessionIdAndUserId(String sessionId, String userId);
}
