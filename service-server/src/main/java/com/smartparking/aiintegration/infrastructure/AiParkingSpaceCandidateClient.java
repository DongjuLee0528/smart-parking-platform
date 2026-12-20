package com.smartparking.aiintegration.infrastructure;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.smartparking.camera.application.CameraException;
import com.smartparking.global.error.ErrorCode;
import com.smartparking.installation.dto.response.GeneratedLineCandidates;
import java.io.IOException;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

@Component
public class AiParkingSpaceCandidateClient {
    private final URI endpoint;
    private final String token;
    private final ObjectMapper mapper;
    private final HttpClient client = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(3)).build();

    public AiParkingSpaceCandidateClient(@Value("${AI_SERVER_BASE_URL:http://localhost:8000}") String baseUrl,
                                         @Value("${CAMERA_PROBE_TOKEN:}") String token, ObjectMapper mapper) {
        this.endpoint = URI.create(baseUrl.replaceAll("/+$", "") +
            "/internal/v1/parking-space-candidates/generate");
        this.token = token;
        this.mapper = mapper;
    }

    public GeneratedLineCandidates generate(byte[] jpeg, int width, int height) {
        if (token.isBlank()) throw unavailable();
        try {
            var request = HttpRequest.newBuilder(endpoint).timeout(Duration.ofSeconds(20))
                .header("Authorization", "Bearer " + token)
                .header("Content-Type", "image/jpeg")
                .POST(HttpRequest.BodyPublishers.ofByteArray(jpeg)).build();
            var response = client.send(request, HttpResponse.BodyHandlers.ofInputStream());
            try (var body = response.body()) {
                if (response.statusCode() != 200) throw unavailable();
                var bytes = body.readNBytes(256 * 1024 + 1);
                if (bytes.length > 256 * 1024) throw unavailable();
                var result = mapper.readValue(bytes, GeneratedLineCandidates.class);
                if (!valid(result, width, height)) throw unavailable();
                return result;
            }
        } catch (IOException exception) {
            throw unavailable();
        } catch (InterruptedException exception) {
            Thread.currentThread().interrupt();
            throw unavailable();
        }
    }

    private boolean valid(GeneratedLineCandidates result, int width, int height) {
        if (result == null || result.width() != width || result.height() != height ||
            result.candidates() == null || result.candidates().size() > 100) return false;
        for (var line : result.candidates()) {
            if (line == null || !"LINE".equals(line.kind()) || line.points() == null ||
                line.points().size() != 2) return false;
            for (var point : line.points()) {
                if (point == null || point.x() == null || point.y() == null ||
                    !Double.isFinite(point.x()) || !Double.isFinite(point.y()) ||
                    point.x() < 0 || point.x() > 1 || point.y() < 0 || point.y() > 1) return false;
            }
            if (line.points().get(0).equals(line.points().get(1))) return false;
        }
        return true;
    }

    private CameraException unavailable() {
        return new CameraException(ErrorCode.AI_SERVICE_UNAVAILABLE,
            "Parking space candidate service is unavailable");
    }
}
