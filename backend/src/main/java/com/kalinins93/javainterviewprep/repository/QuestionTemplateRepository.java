package com.kalinins93.javainterviewprep.repository;

import com.kalinins93.javainterviewprep.model.QuestionTemplate;
import com.kalinins93.javainterviewprep.model.enums.Difficulty;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;
import java.util.List;

public interface QuestionTemplateRepository extends JpaRepository<QuestionTemplate, String> {
    List<QuestionTemplate> findTop5ByActiveTrueAndDifficulty(Difficulty difficulty);

    @Query("SELECT q FROM QuestionTemplate q WHERE q.active = true AND q.difficulty = :difficulty " +
           "AND q.id NOT IN (SELECT a.questionId FROM SessionAnswer a WHERE a.userId = :userId) " +
           "ORDER BY q.topic.name, q.id")
    List<QuestionTemplate> findFreshForUser(@Param("difficulty") Difficulty difficulty, @Param("userId") String userId, Pageable pageable);

    @Query("SELECT q FROM QuestionTemplate q WHERE q.active = true AND q.difficulty = :difficulty ORDER BY q.topic.name, q.id")
    List<QuestionTemplate> findByDifficulty(@Param("difficulty") Difficulty difficulty, Pageable pageable);

    @Query("SELECT q FROM QuestionTemplate q WHERE q.active = true " +
           "AND q.id NOT IN (SELECT a.questionId FROM SessionAnswer a WHERE a.userId = :userId) " +
           "ORDER BY q.topic.name, q.id")
    List<QuestionTemplate> findAnyFreshForUser(@Param("userId") String userId, Pageable pageable);

    @Query("SELECT q FROM QuestionTemplate q WHERE q.active = true ORDER BY q.topic.name, q.id")
    List<QuestionTemplate> findAnyActive(Pageable pageable);
}
