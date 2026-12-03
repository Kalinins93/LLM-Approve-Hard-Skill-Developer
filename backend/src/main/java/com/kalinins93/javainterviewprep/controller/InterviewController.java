package com.kalinins93.javainterviewprep.controller;

import com.kalinins93.javainterviewprep.model.*;
import com.kalinins93.javainterviewprep.model.enums.*;
import com.kalinins93.javainterviewprep.repository.*;
import com.kalinins93.javainterviewprep.service.LlmService;
import com.fasterxml.jackson.databind.JsonNode;
import com.fasterxml.jackson.databind.ObjectMapper;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.Authentication;
import org.springframework.web.bind.annotation.*;
import java.time.Instant;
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
    public ResponseEntity<?> start(Authentication auth, @RequestBody(required = false) Map<String, String> body) {
        var denied = denyAdmin(auth); if (denied != null) return denied;
        String userId = (String) auth.getPrincipal();
        Difficulty level = Difficulty.JUNIOR;
        try { if (body != null && body.get("level") != null) level = Difficulty.valueOf(body.get("level")); } catch (Exception ignored) {}
        var session = sessionRepo.save(InterviewSession.builder().userId(userId).level(level).status(InterviewStatus.IN_PROGRESS).startedAt(Instant.now()).build());
        var questions = questionRepo.findTop5ByActiveTrueAndDifficulty(level).stream().map(q -> Map.of("id", q.getId(), "prompt", q.getPrompt(), "topic", Map.of("id", q.getTopic().getId(), "name", q.getTopic().getName()))).toList();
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
        int score = Math.min(5, Math.max(1, answerText.length() > 80 ? 4 : 2));
        List<String> strengths = List.of("Ответ получен");
        List<String> gaps = List.of("Добавьте детали и примеры");
        String idealAnswer = "";
        String followUp = "Можете привести пример?";
        String feedbackJson = "{\"score\":" + score + ",\"strengths\":[\"Ответ получен\"],\"gaps\":[\"Добавьте детали и примеры\"],\"problemAreas\":[{\"topic\":\"General\",\"severity\":\"MEDIUM\",\"reason\":\"Ответ можно углубить\"}],\"idealAnswer\":\"\",\"followUp\":\"Можете привести пример?\"}";
        if (llmService.isConfigured()) {
            try {
                String prompt = "Question: " + qOpt.get().getPrompt() + "\nReference: " + (qOpt.get().getReferenceAnswer() == null ? "" : qOpt.get().getReferenceAnswer()) + "\nCandidate answer: " + answerText + "\nReturn ONLY JSON with keys: score(0-5), strengths[], gaps[], idealAnswer, followUp.";
                String llm = llmService.chat("You are a senior Java interviewer. Return strict JSON only.", prompt);
                if (llm != null) {
                    String clean = llm.replaceAll("```json|```", "").trim();
                    JsonNode n = mapper.readTree(clean);
                    if (n.has("score")) score = Math.max(0, Math.min(5, n.get("score").asInt(score)));
                    if (n.has("strengths") && n.get("strengths").isArray()) { List<String> s = new ArrayList<>(); n.get("strengths").forEach(x -> s.add(x.asText())); strengths = s; }
                    if (n.has("gaps") && n.get("gaps").isArray()) { List<String> g = new ArrayList<>(); n.get("gaps").forEach(x -> g.add(x.asText())); gaps = g; }
                    if (n.has("idealAnswer")) idealAnswer = n.get("idealAnswer").asText("");
                    if (n.has("followUp")) followUp = n.get("followUp").asText(followUp);
                    feedbackJson = mapper.writeValueAsString(Map.of("score", score, "strengths", strengths, "gaps", gaps, "idealAnswer", idealAnswer, "followUp", followUp, "problemAreas", List.of(Map.of("topic", "General", "severity", "MEDIUM", "reason", gaps.isEmpty() ? "" : gaps.get(0)))));
                }
            } catch (Exception ignored) {}
        }
        var ans = answerRepo.save(SessionAnswer.builder().sessionId(id).userId(userId).questionId(qOpt.get().getId()).answerText(answerText).score(score).feedback(feedbackJson).createdAt(Instant.now()).build());
        return ResponseEntity.status(201).body(Map.of("answer", Map.of("id", ans.getId(), "score", score), "feedback", Map.of("score", score, "gaps", gaps, "strengths", strengths, "followUp", followUp)));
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
            if (a.getScore() != null && a.getScore() <= 3) {
                var q = questionRepo.findById(a.getQuestionId()).orElse(null);
                String topicId = q != null ? q.getTopic().getId() : null;
                var pa = problemRepo.save(ProblemArea.builder().sessionId(id).userId(userId).topicId(topicId).question(q != null ? q.getPrompt() : "Question").severity(ProblemSeverity.MEDIUM).reason("Ответ требует углубления").createdAt(Instant.now()).build());
                reinforcementRepo.save(ReinforcementItem.builder().userId(userId).sessionId(id).problemAreaId(pa.getId()).type(ReinforcementType.EXPLANATION).status(ReinforcementStatus.PENDING).title("Объяснение темы").content("{\"text\":\"Повторите ключевые концепции и примеры.\"}").createdAt(Instant.now()).build());
                reinforcementRepo.save(ReinforcementItem.builder().userId(userId).sessionId(id).problemAreaId(pa.getId()).type(ReinforcementType.TEST).status(ReinforcementStatus.PENDING).title("Тест по теме").content("{\"question\":\"Объясните тему своими словами.\"}").createdAt(Instant.now()).build());
                if (topicId != null) {
                    var st = statRepo.findByUserIdAndTopicId(userId, topicId).orElse(UserKnowledgeStat.builder().userId(userId).topicId(topicId).level(0).attempts(0).correct(0).updatedAt(Instant.now()).build());
                    st.setAttempts(st.getAttempts() + 1);
                    if (a.getScore() >= 4) st.setCorrect(st.getCorrect() + 1);
                    st.setLevel(Math.max(0, Math.min(100, a.getScore() * 20)));
                    statRepo.save(st);
                }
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
