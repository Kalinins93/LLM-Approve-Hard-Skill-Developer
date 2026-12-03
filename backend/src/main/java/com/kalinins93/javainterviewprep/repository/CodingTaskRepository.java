package com.kalinins93.javainterviewprep.repository;

import com.kalinins93.javainterviewprep.model.CodingTask;
import com.kalinins93.javainterviewprep.model.enums.Difficulty;
import org.springframework.data.jpa.repository.JpaRepository;
import java.util.List;

public interface CodingTaskRepository extends JpaRepository<CodingTask, String> {
    List<CodingTask> findTop1ByActiveTrueAndDifficulty(Difficulty difficulty);
}
