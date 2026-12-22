package com.kalinins93.javainterviewprep.controller;

import org.springframework.beans.factory.annotation.Value;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.*;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpResponse;
import java.time.Duration;
import java.util.Map;

@RestController
@RequestMapping("/api/tts")
public class TtsController {
    private final HttpClient http = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(10)).build();

    @Value("${app.tts.url:}")
    private String ttsUrl;

    @GetMapping("/health")
    public ResponseEntity<?> health() {
        return ResponseEntity.ok(Map.of("configured", ttsUrl != null && !ttsUrl.isBlank(), "url", ttsUrl == null ? "" : ttsUrl));
    }

    @PostMapping(produces = "audio/wav")
    public ResponseEntity<?> synth(@RequestBody Map<String, String> body) {
        if (ttsUrl == null || ttsUrl.isBlank()) return ResponseEntity.status(503).body(Map.of("error", "TTS not configured"));
        String text = body.getOrDefault("text", "").trim();
        String language = body.getOrDefault("language", "ru").trim();
        String speaker = body.getOrDefault("speaker", "grigory").trim();
        if (text.isEmpty()) return ResponseEntity.badRequest().body(Map.of("error", "text required"));
        try {
            String json = "{\"text\":" + quote(text) + ",\"language\":" + quote(language) + ",\"speaker\":" + quote(speaker) + "}";
            java.net.http.HttpRequest req = java.net.http.HttpRequest.newBuilder()
                    .uri(URI.create(ttsUrl.replaceAll("/+$", "") + "/tts"))
                    .timeout(Duration.ofSeconds(120))
                    .header("Content-Type", "application/json")
                    .POST(java.net.http.HttpRequest.BodyPublishers.ofString(json))
                    .build();
            HttpResponse<byte[]> resp = http.send(req, HttpResponse.BodyHandlers.ofByteArray());
            if (resp.statusCode() < 200 || resp.statusCode() >= 300) {
                return ResponseEntity.status(502).body(Map.of("error", "TTS service error", "status", resp.statusCode()));
            }
            return ResponseEntity.ok().contentType(MediaType.parseMediaType("audio/wav")).body(resp.body());
        } catch (Exception e) {
            return ResponseEntity.status(502).body(Map.of("error", e.getMessage() == null ? "TTS error" : e.getMessage()));
        }
    }

    private String quote(String s) {
        return "\"" + s.replace("\\", "\\\\").replace("\"", "\\\"").replace("\n", "\\n").replace("\r", "") + "\"";
    }
}
