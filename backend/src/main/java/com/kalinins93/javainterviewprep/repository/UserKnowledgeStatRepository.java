package com.kalinins93.javainterviewprep.repository;

import com.kalinins93.javainterviewprep.model.UserKnowledgeStat;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;
import java.util.Optional;

public interface UserKnowledgeStatRepository extends JpaRepository<UserKnowledgeStat, String> {
    List<UserKnowledgeStat> findByUserIdOrderByUpdatedAtDesc(String userId);
    Optional<UserKnowledgeStat> findByUserIdAndTopicId(String userId, String topicId);
}
