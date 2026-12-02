package com.smartparking.aiintegration.infrastructure;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.smartparking.camera.application.CameraException;
import com.smartparking.global.error.ErrorCode;
import java.io.IOException;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;
import java.time.Instant;
import java.util.Map;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

@Component
public class AiCameraProbeClient {
    private final URI endpoint;
    private final String token;
    private final ObjectMapper mapper;
    private final HttpClient client = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(3)).build();

    public AiCameraProbeClient(@Value("${AI_SERVER_BASE_URL:http://localhost:8000}") String baseUrl,
                               @Value("${CAMERA_PROBE_TOKEN:}") String token, ObjectMapper mapper) {
        this.endpoint = URI.create(baseUrl.replaceAll("/+$", "") + "/internal/v1/cameras/probe");
        this.token = token;
        this.mapper = mapper;
    }

    public ProbeResult probe(String streamKeyRef) {
        if (token.isBlank()) throw unavailable();
        try {
            var request = HttpRequest.newBuilder(endpoint).timeout(Duration.ofSeconds(12))
                .header("Authorization", "Bearer " + token).header("Content-Type", "application/json")
                .POST(HttpRequest.BodyPublishers.ofString(mapper.writeValueAsString(Map.of("streamKeyRef", streamKeyRef))))
                .build();
            var response = client.send(request, HttpResponse.BodyHandlers.ofString());
            if (response.statusCode() != 200) throw unavailable();
            var result = mapper.readValue(response.body(), ProbeResult.class);
            if (result.connected() == null) throw unavailable();
            if (result.connected() && (result.width() == null || result.width() < 1 ||
                result.height() == null || result.height() < 1 || result.lastFrameAt() == null)) {
                throw unavailable();
            }
            return result;
        } catch (IOException exception) {
            throw unavailable();
        } catch (InterruptedException exception) {
            Thread.currentThread().interrupt();
            throw unavailable();
        }
    }

    private CameraException unavailable() {
        return new CameraException(ErrorCode.AI_SERVICE_UNAVAILABLE, "Camera probe service is unavailable");
    }

    public record ProbeResult(Boolean connected, Integer width, Integer height, Instant lastFrameAt) {}
}
