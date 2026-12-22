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
            if (userRepo.count() == 0) {
                userRepo.save(User.builder().email("admin@example.com").passwordHash(encoder.encode("admin12345")).role(Role.ADMIN).status(UserStatus.ACTIVE).build());
                userRepo.save(User.builder().email("user@example.com").passwordHash(encoder.encode("user12345")).role(Role.USER).status(UserStatus.ACTIVE).build());
            }

            Topic core = ensureTopic(topicRepo, "Core Java", "OOP, types, exceptions, JVM basics");
            Topic coll = ensureTopic(topicRepo, "Collections", "List, Set, Map, equals/hashCode");
            Topic conc = ensureTopic(topicRepo, "Concurrency", "Threads, locks, executors, volatile");
            Topic sql = ensureTopic(topicRepo, "SQL и базы данных", "SQL, индексы, транзакции, нормализация");
            Topic testing = ensureTopic(topicRepo, "Тестирование", "Unit/integration tests, test design, QA practices");
            Topic analytics = ensureTopic(topicRepo, "Аналитика", "Требования, метрики, пользовательские сценарии");
            Topic android = ensureTopic(topicRepo, "Android", "Android SDK, lifecycle, architecture, UI");
            Topic frontend = ensureTopic(topicRepo, "Frontend", "HTML/CSS/JS, браузер, фреймворки, API");
            Topic design = ensureTopic(topicRepo, "Архитектура и API", "REST, SOLID, слои, паттерны");
            Topic devops = ensureTopic(topicRepo, "Git и процессы", "Git, CI/CD, code review, teamwork");

            // Core Java
            ensureQuestion(qRepo, core, Difficulty.JUNIOR, "Объясните принципы ООП в Java.", "Инкапсуляция, наследование, полиморфизм, абстракция. Привести примеры.");
            ensureQuestion(qRepo, core, Difficulty.JUNIOR, "Чем отличаются equals() и == в Java?", "== сравнивает ссылки/примитивы, equals() — логическое равенство (если переопределён).");
            ensureQuestion(qRepo, core, Difficulty.JUNIOR, "Что такое исключения в Java? Чем checked отличаются от unchecked?", "Checked проверяются компилятором, unchecked (RuntimeException) — нет. Error — ошибки JVM.");
            ensureQuestion(qRepo, core, Difficulty.MIDDLE, "Как работает Garbage Collector в Java на высоком уровне?", "GC освобождает недостижимые объекты; поколения, pause, GC roots, разные сборщики (G1 и др.).");

            // Collections
            ensureQuestion(qRepo, coll, Difficulty.JUNIOR, "Чем отличается HashMap от TreeMap?", "HashMap O(1) в среднем, без порядка; TreeMap O(log n), отсортирован по ключу.");
            ensureQuestion(qRepo, coll, Difficulty.JUNIOR, "В чём разница между ArrayList и LinkedList?", "ArrayList — массив, быстрый доступ по индексу; LinkedList — узлы, дешёвые вставки/удаления в середине при итераторе.");
            ensureQuestion(qRepo, coll, Difficulty.MIDDLE, "Что нужно учитывать при использовании объекта как ключа в HashMap?", "Контракт equals/hashCode, неизменяемость ключевых полей, корректная реализация hashCode.");

            // Concurrency
            ensureQuestion(qRepo, conc, Difficulty.MIDDLE, "Что такое volatile и когда его использовать?", "Гарантирует видимость и упорядочивание (happens-before), но не атомарность составных операций.");
            ensureQuestion(qRepo, conc, Difficulty.MIDDLE, "Чем отличается synchronized от ReentrantLock?", "ReentrantLock гибче: tryLock, fairness, interruptible; synchronized проще и освобождается автоматически.");

            // SQL/DB
            ensureQuestion(qRepo, sql, Difficulty.JUNIOR, "Что такое первичный ключ и внешний ключ?", "PK уникально идентифицирует строку; FK ссылается на PK другой таблицы и обеспечивает связь/целостность.");
            ensureQuestion(qRepo, sql, Difficulty.JUNIOR, "Чем WHERE отличается от HAVING?", "WHERE фильтрует строки до группировки, HAVING — группы после GROUP BY.");
            ensureQuestion(qRepo, sql, Difficulty.MIDDLE, "Что такое индекс в базе данных и когда он вреден?", "Ускоряет чтение/поиск, но замедляет вставку/обновление и занимает место; вреден при низкой селективности/лишних индексах.");

            // Testing
            ensureQuestion(qRepo, testing, Difficulty.JUNIOR, "Чем unit-тест отличается от integration-теста?", "Unit проверяет малую часть изолированно, integration — взаимодействие компонентов/систем.");
            ensureQuestion(qRepo, testing, Difficulty.JUNIOR, "Что такое позитивные и негативные тест-кейсы?", "Позитивные проверяют корректный сценарий, негативные — обработку ошибок/невалидных данных.");
            ensureQuestion(qRepo, testing, Difficulty.MIDDLE, "Как бы вы тестировали REST API endpoint?", "Проверка статус-кодов, тела ответа, валидации, auth, граничных случаев, ошибок, идемпотентности.");

            // Analytics
            ensureQuestion(qRepo, analytics, Difficulty.JUNIOR, "Что такое пользовательская история (user story) и из чего она состоит?", "Формат As a/I want/So that, критерии приёмки, ценность для пользователя.");
            ensureQuestion(qRepo, analytics, Difficulty.JUNIOR, "Чем функциональные требования отличаются от нефункциональных?", "Функциональные — что система делает; нефункциональные — как (производительность, безопасность, доступность).");
            ensureQuestion(qRepo, analytics, Difficulty.MIDDLE, "Как вы будете собирать требования для новой фичи?", "Интервью стейкхолдеров, анализ текущего процесса, уточнение целей/метрик, user stories, acceptance criteria, прототипы.");

            // Android
            ensureQuestion(qRepo, android, Difficulty.JUNIOR, "Что такое Activity и какие у неё основные состояния жизненного цикла?", "Activity — экран; onCreate/onStart/onResume/onPause/onStop/onDestroy.");
            ensureQuestion(qRepo, android, Difficulty.JUNIOR, "Чем отличается Intent явный от неявного?", "Явный указывает конкретный компонент, неявный — действие/данные, которые может обработать подходящий компонент.");
            ensureQuestion(qRepo, android, Difficulty.MIDDLE, "Зачем нужен ViewModel в Android архитектуре?", "Хранит UI-состояние, переживает конфигурационные изменения, разделяет UI и бизнес-логику.");

            // Frontend
            ensureQuestion(qRepo, frontend, Difficulty.JUNIOR, "Чем отличаются let, const и var в JavaScript?", "var — функциональная область/hoisting; let/const — блочная; const не переassign'ится.");
            ensureQuestion(qRepo, frontend, Difficulty.JUNIOR, "Что такое DOM и как браузер обрабатывает событие клика?", "DOM — дерево документа; событие проходит capture/target/bubble, обработчики слушают события.");
            ensureQuestion(qRepo, frontend, Difficulty.MIDDLE, "Как бы вы оптимизировали загрузку фронтенд-приложения?", "Минификация, lazy loading, кэширование, CDN, сжатие, оптимизация изображений, уменьшение bundle, критический CSS.");

            // Architecture/API
            ensureQuestion(qRepo, design, Difficulty.MIDDLE, "Что такое REST и какие основные принципы?", "Ресурсы, HTTP-методы, stateless, коды ответов, единообразный интерфейс.");
            ensureQuestion(qRepo, design, Difficulty.MIDDLE, "Объясните SOLID на простом примере.", "SRP, OCP, LSP, ISP, DIP — принципы поддерживаемого дизайна; пример с сервисом/интерфейсом.");

            // Processes
            ensureQuestion(qRepo, devops, Difficulty.JUNIOR, "Чем git merge отличается от git rebase?", "merge сохраняет историю ветвления с merge-коммитом; rebase переписывает базу коммитов для линейной истории.");
            ensureQuestion(qRepo, devops, Difficulty.JUNIOR, "Что такое code review и зачем оно нужно?", "Проверка кода коллегами: качество, баги, знания, стандарты, безопасность.");

            if (taskRepo.count() == 0) {
                taskRepo.save(CodingTask.builder().topic(coll).difficulty(Difficulty.JUNIOR).title("First Non-Repeating Character").description("Верни первый неповторяющийся символ или '_'").starterCode("public class Solution {\n    public char firstNonRepeating(String s) {\n        return '_';\n    }\n}\n").testCases("[{\"input\":\"leetcode\",\"expected\":\"l\"}]").active(true).build());
            }
        };
    }

    private Topic ensureTopic(TopicRepository repo, String name, String desc) {
        return repo.findByName(name).orElseGet(() -> repo.save(Topic.builder().name(name).description(desc).build()));
    }

    private void ensureQuestion(QuestionTemplateRepository repo, Topic topic, Difficulty difficulty, String prompt, String reference) {
        boolean exists = repo.findAll().stream().anyMatch(q -> q.getPrompt().equals(prompt));
        if (!exists) {
            repo.save(QuestionTemplate.builder().topic(topic).difficulty(difficulty).prompt(prompt).referenceAnswer(reference).active(true).build());
        }
    }
}
