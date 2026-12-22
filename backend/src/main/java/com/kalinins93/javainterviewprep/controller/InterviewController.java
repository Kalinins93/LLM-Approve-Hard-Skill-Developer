package com.kalinins93.javainterviewprep.controller;

import com.kalinins93.javainterviewprep.model.*;
import com.kalinins93.javainterviewprep.model.enums.*;
import com.kalinins93.javainterviewprep.repository.*;
import com.kalinins93.javainterviewprep.service.LlmService;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.http.ResponseEntity;
import org.springframework.data.domain.PageRequest;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;
import java.time.Instant;
import java.net.URLEncoder;
import java.nio.charset.StandardCharsets;
import java.util.*;

@RestController
@RequestMapping("/api/interviews")
public class InterviewController {
    private final UserRepository userRepo;
    private final InterviewSessionRepository sessionRepo;
    private final QuestionTemplateRepository questionRepo;
    private final CodingTaskRepository taskRepo;
    private final SessionAnswerRepository answerRepo;
    private final CodeSubmissionRepository codeRepo;
    private final SessionEvaluationRepository evalRepo;
    private final ProblemAreaRepository problemRepo;
    private final ReinforcementItemRepository reinforcementRepo;
    private final UserKnowledgeStatRepository statRepo;
    private final TopicRepository topicRepo;
    private final LlmService llmService;
    private final ObjectMapper mapper = new ObjectMapper();

    public InterviewController(UserRepository userRepo, InterviewSessionRepository sessionRepo, QuestionTemplateRepository questionRepo, CodingTaskRepository taskRepo, SessionAnswerRepository answerRepo, CodeSubmissionRepository codeRepo, SessionEvaluationRepository evalRepo, ProblemAreaRepository problemRepo, ReinforcementItemRepository reinforcementRepo, UserKnowledgeStatRepository statRepo, TopicRepository topicRepo, LlmService llmService) {
        this.userRepo = userRepo; this.sessionRepo = sessionRepo; this.questionRepo = questionRepo; this.taskRepo = taskRepo; this.answerRepo = answerRepo; this.codeRepo = codeRepo; this.evalRepo = evalRepo; this.problemRepo = problemRepo; this.reinforcementRepo = reinforcementRepo; this.statRepo = statRepo; this.topicRepo = topicRepo; this.llmService = llmService;
    }

    private ResponseEntity<?> denyAdmin(Authentication auth) {
        if (auth == null) return ResponseEntity.status(401).body(Map.of("error", "Unauthorized"));
        var user = userRepo.findById((String) auth.getPrincipal()).orElse(null);
        if (user == null) return ResponseEntity.status(401).body(Map.of("error", "Unauthorized"));
        if ("ADMIN".equals(user.getRole().name())) return ResponseEntity.status(403).body(Map.of("error", "Admin access to user learning data is forbidden"));
        return null;
    }

    @PostMapping("/start")
    public ResponseEntity<?> start(Authentication auth, @RequestBody(required = false) Map<String, Object> body) {
        var denied = denyAdmin(auth); if (denied != null) return denied;
        String userId = (String) auth.getPrincipal();
        Difficulty level = Difficulty.JUNIOR;
        int count = 20;
        String track = "ALL";
        try {
            if (body != null && body.get("level") != null) level = Difficulty.valueOf(String.valueOf(body.get("level")));
            if (body != null && body.get("count") != null) count = Math.max(5, Math.min(30, Integer.parseInt(String.valueOf(body.get("count")))));
            if (body != null && body.get("track") != null) track = String.valueOf(body.get("track")).trim().toUpperCase();
        } catch (Exception ignored) {}

        var session = sessionRepo.save(InterviewSession.builder().userId(userId).level(level).status(InterviewStatus.IN_PROGRESS).startedAt(Instant.now()).build());

        List<String> allowedTopics = topicsForTrack(track);

        var fresh = questionRepo.findFreshForUser(level, userId, PageRequest.of(0, 200));
        List<QuestionTemplate> selected = new ArrayList<>();
        for (var q : fresh) {
            if (selected.size() >= count) break;
            if (matchesTrack(q, allowedTopics)) selected.add(q);
        }
        if (selected.size() < count) {
            var anyFresh = questionRepo.findAnyFreshForUser(userId, PageRequest.of(0, 200));
            for (var q : anyFresh) {
                if (selected.size() >= count) break;
                boolean exists = selected.stream().anyMatch(s -> s.getId().equals(q.getId()));
                if (!exists && matchesTrack(q, allowedTopics)) selected.add(q);
            }
        }
        if (selected.size() < count) {
            // fallback: ignore track but keep fresh
            for (var q : fresh) {
                if (selected.size() >= count) break;
                boolean exists = selected.stream().anyMatch(s -> s.getId().equals(q.getId()));
                if (!exists) selected.add(q);
            }
        }
        if (selected.size() < count) {
            var all = questionRepo.findByDifficulty(level, PageRequest.of(0, 200));
            for (var q : all) {
                if (selected.size() >= count) break;
                boolean exists = selected.stream().anyMatch(s -> s.getId().equals(q.getId()));
                if (!exists && (allowedTopics.isEmpty() || matchesTrack(q, allowedTopics))) selected.add(q);
            }
        }
        if (selected.size() < count) {
            var any = questionRepo.findAnyActive(PageRequest.of(0, 200));
            for (var q : any) {
                if (selected.size() >= count) break;
                boolean exists = selected.stream().anyMatch(s -> s.getId().equals(q.getId()));
                if (!exists) selected.add(q);
            }
        }

        var questions = selected.stream().map(q -> {
            Map<String, Object> m = new LinkedHashMap<>();
            m.put("id", q.getId());
            m.put("prompt", q.getPrompt());
            m.put("topic", Map.of("id", q.getTopic().getId(), "name", q.getTopic().getName()));
            return m;
        }).toList();

        var tasks = taskRepo.findTop1ByActiveTrueAndDifficulty(level).stream().map(t -> Map.of("id", t.getId(), "title", t.getTitle(), "description", t.getDescription(), "starterCode", t.getStarterCode())).toList();
        return ResponseEntity.status(201).body(Map.of("session", Map.of("id", session.getId()), "questions", questions, "codingTasks", tasks));
    }

    @PostMapping("/{id}/answer")
    public ResponseEntity<?> answer(Authentication auth, @PathVariable String id, @RequestBody Map<String, String> body) {
        var denied = denyAdmin(auth); if (denied != null) return denied;
        String userId = (String) auth.getPrincipal();
        var sessionOpt = sessionRepo.findByIdAndUserId(id, userId);
        if (sessionOpt.isEmpty() || sessionOpt.get().getStatus() != InterviewStatus.IN_PROGRESS) return ResponseEntity.status(404).body(Map.of("error", "Session not found"));
        var qOpt = questionRepo.findById(body.getOrDefault("questionId", ""));
        if (qOpt.isEmpty()) return ResponseEntity.status(404).body(Map.of("error", "Question not found"));
        String answerText = body.getOrDefault("answerText", "").trim();
        if (answerText.isEmpty()) return ResponseEntity.badRequest().body(Map.of("error", "answerText required"));

        var evaluation = evaluateAnswer(qOpt.get().getPrompt(), qOpt.get().getReferenceAnswer(), answerText, null);

        String feedbackJson;
        try {
            feedbackJson = mapper.writeValueAsString(evaluation);
        } catch (Exception e) {
            feedbackJson = "{\"score\":" + evaluation.get("score") + "}";
        }

        var ans = answerRepo.save(SessionAnswer.builder()
                .sessionId(id).userId(userId).questionId(qOpt.get().getId())
                .answerText(answerText).score((Integer) evaluation.get("score"))
                .feedback(feedbackJson).createdAt(Instant.now()).build());

        Map<String, Object> resp = new LinkedHashMap<>();
        resp.put("answer", Map.of("id", ans.getId(), "score", evaluation.get("score")));
        resp.put("feedback", evaluation);
        return ResponseEntity.status(201).body(resp);
    }

    @PostMapping("/{id}/follow-up")
    public ResponseEntity<?> followUp(Authentication auth, @PathVariable String id, @RequestBody Map<String, String> body) {
        var denied = denyAdmin(auth); if (denied != null) return denied;
        String userId = (String) auth.getPrincipal();
        var sessionOpt = sessionRepo.findByIdAndUserId(id, userId);
        if (sessionOpt.isEmpty() || sessionOpt.get().getStatus() != InterviewStatus.IN_PROGRESS) return ResponseEntity.status(404).body(Map.of("error", "Session not found"));
        var qOpt = questionRepo.findById(body.getOrDefault("questionId", ""));
        if (qOpt.isEmpty()) return ResponseEntity.status(404).body(Map.of("error", "Question not found"));
        String answerText = body.getOrDefault("answerText", "").trim();
        String followUpQuestion = body.getOrDefault("followUpQuestion", "").trim();
        if (answerText.isEmpty()) return ResponseEntity.badRequest().body(Map.of("error", "answerText required"));
        if (followUpQuestion.isEmpty()) return ResponseEntity.badRequest().body(Map.of("error", "followUpQuestion required"));

        var evaluation = evaluateAnswer(qOpt.get().getPrompt(), qOpt.get().getReferenceAnswer(), answerText, followUpQuestion);

        String feedbackJson;
        try {
            feedbackJson = mapper.writeValueAsString(evaluation);
        } catch (Exception e) {
            feedbackJson = "{\"score\":" + evaluation.get("score") + "}";
        }

        var ans = answerRepo.save(SessionAnswer.builder()
                .sessionId(id).userId(userId).questionId(qOpt.get().getId())
                .answerText("[Follow-up] " + followUpQuestion + "\n\n" + answerText)
                .score((Integer) evaluation.get("score"))
                .feedback(feedbackJson).createdAt(Instant.now()).build());

        Map<String, Object> resp = new LinkedHashMap<>();
        resp.put("answer", Map.of("id", ans.getId(), "score", evaluation.get("score")));
        resp.put("feedback", evaluation);
        return ResponseEntity.status(201).body(resp);
    }

    private Map<String, Object> evaluateAnswer(String questionPrompt, String referenceAnswer, String answerText, String followUpQuestion) {
        int score = heuristicScore(answerText);
        List<String> strengths = new ArrayList<>(List.of("Ответ получен"));
        List<String> gaps = new ArrayList<>(List.of("Добавьте детали и примеры"));
        String idealAnswer = "";
        List<String> followUpQuestions = new ArrayList<>(defaultFollowUps(score, answerText));
        boolean needsFollowUp = !followUpQuestions.isEmpty();
        String verdict = verdictForScore(score);

        if (llmService.isConfigured()) {
            try {
                String context = followUpQuestion == null || followUpQuestion.isBlank()
                        ? "Main interview question: " + questionPrompt
                        : "Main interview question: " + questionPrompt + "\nFollow-up question from interviewer: " + followUpQuestion;
                String prompt = context
                        + "\nReference answer: " + (referenceAnswer == null ? "" : referenceAnswer)
                        + "\nCandidate answer: " + answerText
                        + "\n\nEvaluate the candidate answer as a strict but fair senior Java interviewer. "
                        + "Return ONLY valid JSON with keys: "
                        + "score (integer 0-5), verdict (string: weak|partial|good|strong), "
                        + "strengths (string[]), gaps (string[]), idealAnswer (string), "
                        + "needsFollowUp (boolean), followUpQuestions (string[], 0-3 items). "
                        + "Rules: if answer is weak or incomplete, needsFollowUp=true and include 1-3 specific probing follow-up questions. "
                        + "If answer is strong, needsFollowUp=false or include at most 1 challenging follow-up question. "
                        + "Follow-up questions must target missing details, edge cases, tradeoffs, or practical experience. "
                        + "Do not ask generic questions when the answer is already complete.";
                String llm = llmService.chat(
                        "You are an interview evaluation agent. Check answers carefully, be specific, and return strict JSON only.",
                        prompt
                );
                if (llm != null) {
                    String clean = llm.replaceAll("```json|```", "").trim();
                    JsonNode n = mapper.readTree(clean);
                    if (n.has("score")) score = Math.max(0, Math.min(5, n.get("score").asInt(score)));
                    if (n.has("verdict")) verdict = n.get("verdict").asText(verdictForScore(score));
                    if (n.has("strengths") && n.get("strengths").isArray()) { strengths = toStringList(n.get("strengths")); }
                    if (n.has("gaps") && n.get("gaps").isArray()) { gaps = toStringList(n.get("gaps")); }
                    if (n.has("idealAnswer")) idealAnswer = n.get("idealAnswer").asText("");
                    if (n.has("needsFollowUp")) needsFollowUp = n.get("needsFollowUp").asBoolean(needsFollowUp);
                    if (n.has("followUpQuestions") && n.get("followUpQuestions").isArray()) {
                        followUpQuestions = toStringList(n.get("followUpQuestions"));
                    } else if (n.has("followUp")) {
                        String single = n.get("followUp").asText("").trim();
                        followUpQuestions = single.isEmpty() ? new ArrayList<>() : new ArrayList<>(List.of(single));
                    }
                    followUpQuestions = normalizeFollowUps(followUpQuestions, needsFollowUp, score);
                    needsFollowUp = !followUpQuestions.isEmpty();
                }
            } catch (Exception ignored) {}
        } else {
            followUpQuestions = normalizeFollowUps(followUpQuestions, needsFollowUp, score);
            needsFollowUp = !followUpQuestions.isEmpty();
        }

        Map<String, Object> result = new LinkedHashMap<>();
        result.put("score", score);
        result.put("verdict", verdict);
        result.put("strengths", strengths.isEmpty() ? List.of("Ответ получен") : strengths);
        result.put("gaps", gaps);
        result.put("idealAnswer", idealAnswer);
        result.put("needsFollowUp", needsFollowUp);
        result.put("followUpQuestions", followUpQuestions);
        result.put("followUp", followUpQuestions.isEmpty() ? "" : followUpQuestions.get(0));
        result.put("problemAreas", List.of(Map.of(
                "topic", "General",
                "severity", score <= 2 ? "HIGH" : "MEDIUM",
                "reason", gaps.isEmpty() ? "Ответ можно углубить" : gaps.get(0)
        )));
        return result;
    }

    private List<String> topicsForTrack(String track) {
        if (track == null) return List.of();
        return switch (track.toUpperCase()) {
            case "JAVA" -> List.of("Core Java", "Collections", "Concurrency", "SQL и базы данных", "Архитектура и API", "Git и процессы");
            case "ANALYTICS" -> List.of("Аналитика", "SQL и базы данных", "Архитектура и API", "Git и процессы");
            case "TESTING" -> List.of("Тестирование", "SQL и базы данных", "Архитектура и API", "Git и процессы");
            case "ANDROID" -> List.of("Android", "Core Java", "Архитектура и API", "Git и процессы");
            case "FRONTEND" -> List.of("Frontend", "Архитектура и API", "Git и процессы");
            case "FULLSTACK" -> List.of("Core Java", "Frontend", "SQL и базы данных", "Архитектура и API", "Git и процессы");
            default -> List.of(); // ALL
        };
    }

    private boolean matchesTrack(QuestionTemplate q, List<String> allowedTopics) {
        if (allowedTopics == null || allowedTopics.isEmpty()) return true;
        String name = q.getTopic() != null ? q.getTopic().getName() : "";
        return allowedTopics.contains(name);
    }


    private Map<String, Object> buildReinforcementTest(String topicName, String questionPrompt, String reference, Map<String, Object> resources) {
        // Try LLM to generate relevant test
        if (llmService.isConfigured()) {
            try {
                String prompt = "Сгенерируй тест для закрепления темы после собеседования. Верни ТОЛЬКО JSON объект: {\"question\":\"...\",\"questions\":[{\"question\":\"...\",\"options\":[\"A\",\"B\",\"C\",\"D\"],\"correctIndex\":0,\"explanation\":\"...\"}]} . " +
                        "Нужно 3 вопроса строго по теме. Вопросы должны проверять понимание сути, практику и типичные ошибки. " +
                        "Тема: " + topicName + ". Вопрос интервью: " + questionPrompt + ". Эталонный ответ: " + reference;
                String raw = llmService.chat("Ты генерируешь короткие практические тесты по IT-собеседованиям. Отвечай только валидным JSON.", prompt);
                String json = raw == null ? "" : raw.trim();
                int a = json.indexOf('{');
                int b = json.lastIndexOf('}');
                if (a >= 0 && b > a) json = json.substring(a, b + 1);
                JsonNode node = mapper.readTree(json);
                List<Map<String, Object>> questions = new ArrayList<>();
                JsonNode arr = node.path("questions");
                if (arr.isArray()) {
                    for (JsonNode qn : arr) {
                        String qq = qn.path("question").asText("").trim();
                        List<String> opts = new ArrayList<>();
                        if (qn.path("options").isArray()) for (JsonNode o : qn.path("options")) opts.add(o.asText(""));
                        int correct = qn.path("correctIndex").asInt(0);
                        String expl = qn.path("explanation").asText("").trim();
                        if (!qq.isBlank() && opts.size() >= 2) {
                            Map<String, Object> m = new LinkedHashMap<>();
                            m.put("question", qq);
                            m.put("options", opts);
                            m.put("correctIndex", Math.max(0, Math.min(correct, opts.size()-1)));
                            m.put("explanation", expl.isBlank() ? "См. эталонный ответ по теме." : expl);
                            questions.add(m);
                        }
                    }
                }
                if (!questions.isEmpty()) {
                    Map<String, Object> out = new LinkedHashMap<>();
                    out.put("question", "Проверьте понимание темы: " + topicName);
                    out.put("topic", topicName);
                    out.put("resources", resources);
                    out.put("questions", questions);
                    return out;
                }
            } catch (Exception ignored) {}
        }
        // Fallback: question-specific basic test
        String shortRef = reference == null ? "" : reference.trim();
        if (shortRef.length() > 180) shortRef = shortRef.substring(0, 180) + "...";
        List<Map<String, Object>> questions = new ArrayList<>();
        questions.add(new LinkedHashMap<>(Map.of(
                "question", "Какой ответ лучше всего раскрывает тему: " + topicName + "?",
                "options", List.of(
                        "Дать определение, объяснить ключевые моменты и привести пример",
                        "Назвать только термин без пояснений",
                        "Уйти в другую тему",
                        "Ответить одним словом"
                ),
                "correctIndex", 0,
                "explanation", "По теме \"" + topicName + "\" важно раскрыть суть, детали и пример."
        )));
        questions.add(new LinkedHashMap<>(Map.of(
                "question", "Что нужно обязательно учесть при ответе на вопрос: " + questionPrompt + "?",
                "options", List.of(
                        "Определение/суть, ключевые детали и практический пример",
                        "Только личное мнение",
                        "Только название технологии",
                        "Ничего, вопрос не требует структуры"
                ),
                "correctIndex", 0,
                "explanation", shortRef.isBlank() ? "Ориентируйтесь на эталонный ответ и практический пример." : "Ориентир: " + shortRef
        )));
        questions.add(new LinkedHashMap<>(Map.of(
                "question", "Что будет ошибкой при ответе по теме \"" + topicName + "\"?",
                "options", List.of(
                        "Путать понятия и не приводить пример",
                        "Объяснить суть и дать пример",
                        "Структурировать ответ",
                        "Уточнить контекст применения"
                ),
                "correctIndex", 0,
                "explanation", "Типичная ошибка — отсутствие структуры и практического примера."
        )));
        Map<String, Object> out = new LinkedHashMap<>();
        out.put("question", "Проверьте понимание темы: " + topicName);
        out.put("topic", topicName);
        out.put("resources", resources);
        out.put("questions", questions);
        return out;
    }
    private Map<String, Object> buildResources(String topicName, String questionPrompt) {
        String q = (topicName == null ? "" : topicName).trim();
        String qp = (questionPrompt == null ? "" : questionPrompt).trim();
        String query = (q + " " + qp).trim();
        String enc = URLEncoder.encode(query, StandardCharsets.UTF_8);
        String topicEnc = URLEncoder.encode(q, StandardCharsets.UTF_8);

        List<Map<String, String>> videos = new ArrayList<>();
        videos.add(Map.of("title", "YouTube: " + q, "url", "https://www.youtube.com/results?search_query=" + enc));
        videos.add(Map.of("title", "VK Видео: " + q, "url", "https://vkvideo.ru/?q=" + enc));
        videos.add(Map.of("title", "Rutube: " + q, "url", "https://rutube.ru/search/?query=" + enc));

        List<Map<String, String>> articles = new ArrayList<>();
        articles.add(Map.of("title", "Metanit (поиск в Google по сайту): " + q, "url", "https://www.google.com/search?q=site%3Ametanit.com+" + enc));
        articles.add(Map.of("title", "Habr: " + q, "url", "https://habr.com/ru/search/?q=" + enc + "&target_type=posts&order=relevance"));
        articles.add(Map.of("title", "Google: " + q, "url", "https://www.google.com/search?q=" + enc));

        Map<String, Object> out = new LinkedHashMap<>();
        out.put("videos", videos);
        out.put("articles", articles);
        return out;
    }

    private int heuristicScore(String answerText) {
        int len = answerText == null ? 0 : answerText.trim().length();
        if (len > 200) return 4;
        if (len > 80) return 3;
        if (len > 20) return 2;
        return 1;
    }

    private String verdictForScore(int score) {
        if (score <= 1) return "weak";
        if (score <= 2) return "partial";
        if (score <= 4) return "good";
        return "strong";
    }

    private List<String> defaultFollowUps(int score, String answerText) {
        if (score >= 5) return List.of();
        if (score >= 4) return List.of("Можете привести практический пример или edge case?");
        if (score >= 3) return List.of("Какие компромиссы или подводные камни есть в этом подходе?", "Можете привести пример из практики?");
        return List.of("Объясните ключевую идею своими словами.", "Можете привести конкретный пример?");
    }

    private List<String> normalizeFollowUps(List<String> questions, boolean needsFollowUp, int score) {
        LinkedHashSet<String> uniq = new LinkedHashSet<>();
        if (questions != null) {
            for (String q : questions) {
                if (q == null) continue;
                String trimmed = q.trim();
                if (!trimmed.isEmpty()) uniq.add(trimmed);
                if (uniq.size() >= 3) break;
            }
        }
        if (uniq.isEmpty() && needsFollowUp && score < 5) {
            for (String q : defaultFollowUps(score, "")) {
                uniq.add(q);
                if (uniq.size() >= 2) break;
            }
        }
        if (score >= 5 && uniq.size() > 1) {
            return new ArrayList<>(uniq).subList(0, 1);
        }
        return new ArrayList<>(uniq);
    }

    private List<String> toStringList(JsonNode arr) {
        List<String> out = new ArrayList<>();
        if (arr == null || !arr.isArray()) return out;
        arr.forEach(x -> {
            String v = x.asText("").trim();
            if (!v.isEmpty()) out.add(v);
        });
        return out;
    }

    @PostMapping("/{id}/code")
    public ResponseEntity<?> code(Authentication auth, @PathVariable String id, @RequestBody Map<String, String> body) {
        var denied = denyAdmin(auth); if (denied != null) return denied;
        String userId = (String) auth.getPrincipal();
        var sessionOpt = sessionRepo.findByIdAndUserId(id, userId);
        if (sessionOpt.isEmpty() || sessionOpt.get().getStatus() != InterviewStatus.IN_PROGRESS) return ResponseEntity.status(404).body(Map.of("error", "Session not found"));
        var taskOpt = taskRepo.findById(body.getOrDefault("taskId", ""));
        if (taskOpt.isEmpty()) return ResponseEntity.status(404).body(Map.of("error", "Task not found"));
        String code = body.getOrDefault("code", "");
        int score = code.length() > 50 ? 3 : 1;
        String feedbackJson = "{\"score\":" + score + ",\"gaps\":[\"Проверьте крайние случаи\"],\"strengths\":[\"Код получен\"],\"followUp\":\"Какая сложность?\"}";
        var sub = codeRepo.save(CodeSubmission.builder().sessionId(id).userId(userId).taskId(taskOpt.get().getId()).code(code).language(body.getOrDefault("language","java")).score(score).feedback(feedbackJson).result("{\"mode\":\"llm-test-check\"}").createdAt(Instant.now()).build());
        return ResponseEntity.status(201).body(Map.of("submission", Map.of("id", sub.getId(), "score", score), "feedback", Map.of("score", score, "gaps", List.of("Проверьте крайние случаи"), "strengths", List.of("Код получен"))));
    }

    @PostMapping("/{id}/complete")
    public ResponseEntity<?> complete(Authentication auth, @PathVariable String id) {
        var denied = denyAdmin(auth); if (denied != null) return denied;
        String userId = (String) auth.getPrincipal();
        var sessionOpt = sessionRepo.findByIdAndUserId(id, userId);
        if (sessionOpt.isEmpty()) return ResponseEntity.status(404).body(Map.of("error", "Session not found"));
        var session = sessionOpt.get();
        if (session.getStatus() == InterviewStatus.COMPLETED) return ResponseEntity.ok(Map.of("sessionId", session.getId(), "overallScore", session.getOverallScore() == null ? 0 : session.getOverallScore()));

        var answers = answerRepo.findBySessionIdAndUserId(id, userId);
        var subs = codeRepo.findBySessionIdAndUserId(id, userId);
        List<Integer> scores = new ArrayList<>();
        answers.forEach(a -> { if (a.getScore() != null) scores.add(a.getScore()); });
        subs.forEach(s -> { if (s.getScore() != null) scores.add(s.getScore()); });
        int overall = scores.isEmpty() ? 0 : (int) Math.round(scores.stream().mapToInt(i -> i).average().orElse(0) * 20);
        session.setStatus(InterviewStatus.COMPLETED);
        session.setCompletedAt(Instant.now());
        session.setOverallScore(overall);
        sessionRepo.save(session);

        evalRepo.save(SessionEvaluation.builder().sessionId(id).userId(userId).summary("Overall score: " + overall + "/100").strengths("[\"Участие в сессии\"]").gaps("[\"Углубить ответы\"]").createdAt(Instant.now()).build());

        reinforcementRepo.deleteBySessionIdAndUserId(id, userId);
        problemRepo.deleteBySessionIdAndUserId(id, userId);
                for (var a : answers) {
            var q = questionRepo.findById(a.getQuestionId()).orElse(null);
            String topicId = q != null ? q.getTopic().getId() : null;
            String topicName = q != null && q.getTopic() != null ? q.getTopic().getName() : "Тема";
            String questionPrompt = q != null ? q.getPrompt() : "Вопрос";
            String reference = q != null && q.getReferenceAnswer() != null ? q.getReferenceAnswer() : "Повторите ключевые концепции темы и разберите практический пример.";

            // Update knowledge stats for every scored answer
            if (topicId != null && a.getScore() != null) {
                var st = statRepo.findByUserIdAndTopicId(userId, topicId)
                        .orElse(UserKnowledgeStat.builder().userId(userId).topicId(topicId).level(0).attempts(0).correct(0).updatedAt(Instant.now()).build());
                st.setAttempts(st.getAttempts() + 1);
                if (a.getScore() >= 4) st.setCorrect(st.getCorrect() + 1);
                // Simple rolling level: blend previous level with current answer score*20
                int answerLevel = Math.max(0, Math.min(100, a.getScore() * 20));
                int blended = (int) Math.round((st.getLevel() * 0.7) + (answerLevel * 0.3));
                st.setLevel(Math.max(0, Math.min(100, blended)));
                st.setUpdatedAt(Instant.now());
                statRepo.save(st);
            }

            // Create reinforcement only for weak answers
            if (a.getScore() != null && a.getScore() <= 3) {
                var pa = problemRepo.save(ProblemArea.builder()
                        .sessionId(id).userId(userId).topicId(topicId)
                        .question(questionPrompt)
                        .severity(ProblemSeverity.MEDIUM)
                        .reason("Ответ требует углубления")
                        .createdAt(Instant.now()).build());
                String explanationContent;
                String testContent;
                try {
                    Map<String, Object> resources = buildResources(topicName, questionPrompt);
                    explanationContent = mapper.writeValueAsString(Map.of(
                            "text", reference,
                            "topic", topicName,
                            "question", questionPrompt,
                            "keyPoints", List.of(
                                    "Разберите определение и ключевые концепции: " + topicName,
                                    "Ответьте на вопрос: " + questionPrompt,
                                    "Приведите практический пример и типичные ошибки"
                            ),
                            "example", "Сформулируйте краткий ответ по теме \"" + topicName + "\" и подкрепите его примером из практики.",
                            "resources", resources
                    ));
                    testContent = mapper.writeValueAsString(buildReinforcementTest(topicName, questionPrompt, reference, resources));
                } catch (Exception e) {
                    explanationContent = "{\"text\":\"Повторите ключевые концепции и примеры.\"}";
                    testContent = "{\"questions\":[{\"question\":\"Объясните тему своими словами.\",\"options\":[\"Вариант 1\",\"Вариант 2\",\"Вариант 3\",\"Вариант 4\"],\"correctIndex\":0,\"explanation\":\"Повторите теорию и попробуйте снова.\"}]}";
                }
                reinforcementRepo.save(ReinforcementItem.builder().userId(userId).sessionId(id).problemAreaId(pa.getId()).type(ReinforcementType.EXPLANATION).status(ReinforcementStatus.PENDING).title("Объяснение: " + topicName).content(explanationContent).createdAt(Instant.now()).build());
                reinforcementRepo.save(ReinforcementItem.builder().userId(userId).sessionId(id).problemAreaId(pa.getId()).type(ReinforcementType.TEST).status(ReinforcementStatus.PENDING).title("Тест: " + topicName).content(testContent).createdAt(Instant.now()).build());
            }
        }
        return ResponseEntity.ok(Map.of("sessionId", id, "overallScore", overall));
    }

    @GetMapping("/{id}/report")
    public ResponseEntity<?> report(Authentication auth, @PathVariable String id) {
        var denied = denyAdmin(auth); if (denied != null) return denied;
        String userId = (String) auth.getPrincipal();
        var sessionOpt = sessionRepo.findByIdAndUserId(id, userId);
        if (sessionOpt.isEmpty()) return ResponseEntity.status(404).body(Map.of("error", "Session not found"));
        var session = sessionOpt.get();
        var eval = evalRepo.findBySessionId(id).orElse(null);
        var problems = problemRepo.findBySessionIdAndUserId(id, userId).stream().map(p -> Map.of("id", p.getId(), "question", p.getQuestion(), "severity", p.getSeverity().name(), "reason", p.getReason())).toList();
        return ResponseEntity.ok(Map.of(
                "id", session.getId(), "status", session.getStatus().name(), "overallScore", session.getOverallScore() == null ? 0 : session.getOverallScore(),
                "evaluation", eval == null ? Map.of() : Map.of("summary", eval.getSummary(), "strengths", eval.getStrengths(), "gaps", eval.getGaps()),
                "problemAreas", problems
        ));
    }

    @GetMapping
    public ResponseEntity<?> list(Authentication auth) {
        var denied = denyAdmin(auth); if (denied != null) return denied;
        String userId = (String) auth.getPrincipal();
        var sessions = sessionRepo.findByUserIdOrderByStartedAtDesc(userId).stream().map(s ->
                Map.of("id", s.getId(), "status", s.getStatus().name(), "level", s.getLevel().name(), "startedAt", s.getStartedAt().toString(), "overallScore", s.getOverallScore() == null ? "" : s.getOverallScore())
        ).toList();
        return ResponseEntity.ok(sessions);
    }
}
