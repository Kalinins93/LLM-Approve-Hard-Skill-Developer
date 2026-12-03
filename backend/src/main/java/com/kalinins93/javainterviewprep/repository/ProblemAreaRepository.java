package com.kalinins93.javainterviewprep.repository;

import com.kalinins93.javainterviewprep.model.ProblemArea;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;

public interface ProblemAreaRepository extends JpaRepository<ProblemArea, String> {
    List<ProblemArea> findBySessionIdAndUserId(String sessionId, String userId);
    List<ProblemArea> findByUserId(String userId);
    long countByUserId(String userId);
    void deleteBySessionIdAndUserId(String sessionId, String userId);
}
