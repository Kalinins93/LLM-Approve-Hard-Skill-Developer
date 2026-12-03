package com.kalinins93.javainterviewprep.repository;

import com.kalinins93.javainterviewprep.model.QuestionTemplate;
import com.kalinins93.javainterviewprep.model.enums.Difficulty;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;

public interface QuestionTemplateRepository extends JpaRepository<QuestionTemplate, String> {
    List<QuestionTemplate> findTop5ByActiveTrueAndDifficulty(Difficulty difficulty);
}
