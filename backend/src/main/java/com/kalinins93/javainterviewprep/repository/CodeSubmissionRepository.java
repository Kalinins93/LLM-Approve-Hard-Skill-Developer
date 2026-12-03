package com.kalinins93.javainterviewprep.repository;

import com.kalinins93.javainterviewprep.model.CodeSubmission;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;

public interface CodeSubmissionRepository extends JpaRepository<CodeSubmission, String> {
    List<CodeSubmission> findBySessionIdAndUserId(String sessionId, String userId);
}
