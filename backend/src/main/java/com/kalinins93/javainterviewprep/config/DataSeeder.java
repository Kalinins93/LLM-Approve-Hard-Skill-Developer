package com.kalinins93.javainterviewprep.config;

import com.kalinins93.javainterviewprep.model.*;
import com.kalinins93.javainterviewprep.model.enums.*;
import com.kalinins93.javainterviewprep.repository.*;
import org.springframework.boot.CommandLineRunner;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.security.crypto.password.PasswordEncoder;
import java.util.List;

@Configuration
public class DataSeeder {
    @Bean
    CommandLineRunner seed(UserRepository userRepo, TopicRepository topicRepo, QuestionTemplateRepository qRepo, CodingTaskRepository taskRepo, PasswordEncoder encoder) {
        return args -> {
            if (userRepo.count() > 0) return;
            userRepo.save(User.builder().email("admin@example.com").passwordHash(encoder.encode("admin12345")).role(Role.ADMIN).status(UserStatus.ACTIVE).build());
            userRepo.save(User.builder().email("user@example.com").passwordHash(encoder.encode("user12345")).role(Role.USER).status(UserStatus.ACTIVE).build());

            Topic core = topicRepo.save(Topic.builder().name("Core Java").description("OOP, types, exceptions").build());
            Topic coll = topicRepo.save(Topic.builder().name("Collections").description("List, Set, Map").build());
            Topic conc = topicRepo.save(Topic.builder().name("Concurrency").description("Threads, locks, executors").build());

            qRepo.save(QuestionTemplate.builder().topic(core).difficulty(Difficulty.JUNIOR).prompt("Объясните принципы ООП в Java.").referenceAnswer("Инкапсуляция, наследование, полиморфизм, абстракция.").active(true).build());
            qRepo.save(QuestionTemplate.builder().topic(coll).difficulty(Difficulty.JUNIOR).prompt("Чем отличается HashMap от TreeMap?").referenceAnswer("HashMap O(1) без порядка, TreeMap O(log n) с сортировкой.").active(true).build());
            qRepo.save(QuestionTemplate.builder().topic(conc).difficulty(Difficulty.MIDDLE).prompt("Что такое volatile?").referenceAnswer("Гарантия видимости, happens-before, не атомарность составных действий.").active(true).build());

            taskRepo.save(CodingTask.builder().topic(coll).difficulty(Difficulty.JUNIOR).title("First Non-Repeating Character").description("Верните первый неповторяющийся символ или '_'").starterCode("public class Solution {\n    public char firstNonRepeating(String s) {\n        return '_';\n    }\n}\n").testCases("[{\"input\":\"leetcode\",\"expected\":\"l\"}]").active(true).build());
        };
    }
}
