package com.kalinins93.javainterviewprep.repository;

import com.kalinins93.javainterviewprep.model.Topic;
import org.springframework.data.jpa.repository.JpaRepository;

public interface TopicRepository extends JpaRepository<Topic, String> {}
