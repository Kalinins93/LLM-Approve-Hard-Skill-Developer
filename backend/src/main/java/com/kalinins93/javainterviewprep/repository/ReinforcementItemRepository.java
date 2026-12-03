package com.kalinins93.javainterviewprep.repository;

import com.kalinins93.javainterviewprep.model.ReinforcementItem;
import com.kalinins93.javainterviewprep.model.enums.ReinforcementStatus;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;
import java.util.Optional;

public interface ReinforcementItemRepository extends JpaRepository<ReinforcementItem, String> {
    List<ReinforcementItem> findByUserIdOrderByStatusAscCreatedAtDesc(String userId);
    Optional<ReinforcementItem> findByIdAndUserId(String id, String userId);
    long countByUserIdAndStatus(String userId, ReinforcementStatus status);
    void deleteBySessionIdAndUserId(String sessionId, String userId);
    List<ReinforcementItem> findByProblemAreaIdAndUserIdOrderByCreatedAtAsc(String problemAreaId, String userId);
}
