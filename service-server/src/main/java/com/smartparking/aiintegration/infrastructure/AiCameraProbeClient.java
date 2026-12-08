package com.smartparking.aiintegration.infrastructure;

import com.fasterxml.jackson.databind.ObjectMapper;
import com.smartparking.camera.application.CameraException;
import com.smartparking.global.error.ErrorCode;
import java.io.IOException;
import java.io.InputStream;
import java.net.URI;
import java.net.http.HttpClient;
import java.net.http.HttpRequest;
import java.net.http.HttpResponse;
import java.time.Duration;
import java.time.Instant;
import java.time.format.DateTimeParseException;
import java.util.Map;
import java.util.NoSuchElementException;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.stereotype.Component;

@Component
public class AiCameraProbeClient {
    private final URI endpoint;
    private final URI captureEndpoint;
    private final String token;
    private final ObjectMapper mapper;
    private final HttpClient client = HttpClient.newBuilder().connectTimeout(Duration.ofSeconds(3)).build();

    public AiCameraProbeClient(@Value("${AI_SERVER_BASE_URL:http://localhost:8000}") String baseUrl,
                               @Value("${CAMERA_PROBE_TOKEN:}") String token, ObjectMapper mapper) {
        var base = baseUrl.replaceAll("/+$", "") + "/internal/v1/cameras/";
        this.endpoint = URI.create(base + "probe");
        this.captureEndpoint = URI.create(base + "capture");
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

    public CapturedImage capture(String streamKeyRef) {
        if (token.isBlank()) throw unavailable();
        try {
            var request = HttpRequest.newBuilder(captureEndpoint).timeout(Duration.ofSeconds(12))
                .header("Authorization", "Bearer " + token).header("Content-Type", "application/json")
                .POST(HttpRequest.BodyPublishers.ofString(mapper.writeValueAsString(Map.of("streamKeyRef", streamKeyRef))))
                .build();
            var response = client.send(request, HttpResponse.BodyHandlers.ofInputStream());
            try (InputStream body = response.body()) {
                if (response.statusCode() == 503) {
                    throw new CameraException(ErrorCode.CAMERA_STREAM_UNAVAILABLE, "Camera stream unavailable");
                }
                if (response.statusCode() != 200 ||
                    !response.headers().firstValue("Content-Type").orElse("").equals("image/jpeg")) throw unavailable();
                int width = Integer.parseInt(response.headers().firstValue("X-Image-Width").orElseThrow());
                int height = Integer.parseInt(response.headers().firstValue("X-Image-Height").orElseThrow());
                var capturedAt = Instant.parse(response.headers().firstValue("X-Captured-At").orElseThrow());
                var jpeg = body.readNBytes(5 * 1024 * 1024 + 1);
                if (width < 1 || height < 1 || (long) width * height > 16_000_000 ||
                    jpeg.length < 4 || jpeg.length > 5 * 1024 * 1024 ||
                    jpeg[0] != (byte) 0xff || jpeg[1] != (byte) 0xd8 ||
                    jpeg[jpeg.length - 2] != (byte) 0xff || jpeg[jpeg.length - 1] != (byte) 0xd9) throw unavailable();
                return new CapturedImage(jpeg, width, height, capturedAt);
            }
        } catch (IOException | DateTimeParseException | NumberFormatException | NoSuchElementException exception) {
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
    public record CapturedImage(byte[] jpeg, int width, int height, Instant capturedAt) {}
}
