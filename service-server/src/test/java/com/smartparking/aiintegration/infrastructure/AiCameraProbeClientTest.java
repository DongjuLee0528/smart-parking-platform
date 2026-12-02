package com.smartparking.aiintegration.infrastructure;

import static org.assertj.core.api.Assertions.*;

import com.fasterxml.jackson.databind.json.JsonMapper;
import com.smartparking.camera.application.CameraException;
import com.smartparking.global.error.ErrorCode;
import com.sun.net.httpserver.HttpServer;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.time.Instant;
import java.util.concurrent.atomic.AtomicReference;
import org.junit.jupiter.api.Test;

class AiCameraProbeClientTest {
    private final JsonMapper mapper = JsonMapper.builder().findAndAddModules().build();

    @Test
    void sendsReferenceAndTokenWithoutRawStreamAddress() throws Exception {
        var auth = new AtomicReference<String>();
        var body = new AtomicReference<String>();
        var server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        server.createContext("/internal/v1/cameras/probe", exchange -> {
            auth.set(exchange.getRequestHeaders().getFirst("Authorization"));
            body.set(new String(exchange.getRequestBody().readAllBytes(), StandardCharsets.UTF_8));
            byte[] response = """
                {"connected":true,"width":1920,"height":1080,"lastFrameAt":"2026-12-01T00:00:00Z"}
                """.getBytes(StandardCharsets.UTF_8);
            exchange.sendResponseHeaders(200, response.length);
            exchange.getResponseBody().write(response);
            exchange.close();
        });
        server.start();
        try {
            var client = new AiCameraProbeClient("http://127.0.0.1:" + server.getAddress().getPort(),
                "test-only-token", mapper);
            var result = client.probe("CAMERA_ENTRANCE_RTSP");
            assertThat(result.connected()).isTrue();
            assertThat(result.width()).isEqualTo(1920);
            assertThat(result.lastFrameAt()).isEqualTo(Instant.parse("2026-12-01T00:00:00Z"));
            assertThat(auth.get()).isEqualTo("Bearer test-only-token");
            assertThat(body.get()).contains("CAMERA_ENTRANCE_RTSP").doesNotContain("rtsp://");
        } finally {
            server.stop(0);
        }
    }

    @Test
    void refusesToCallAiWithoutConfiguredToken() {
        var client = new AiCameraProbeClient("http://127.0.0.1:1", "", mapper);
        assertThatThrownBy(() -> client.probe("CAMERA_ENTRANCE_RTSP"))
            .isInstanceOfSatisfying(CameraException.class,
                error -> assertThat(error.getCode()).isEqualTo(ErrorCode.AI_SERVICE_UNAVAILABLE));
    }

    @Test
    void reportsUnavailableServiceWithoutLeakingTransportDetails() {
        var client = new AiCameraProbeClient("http://127.0.0.1:1", "test-only-token", mapper);
        assertThatThrownBy(() -> client.probe("CAMERA_ENTRANCE_RTSP"))
            .isInstanceOfSatisfying(CameraException.class, error -> {
                assertThat(error.getCode()).isEqualTo(ErrorCode.AI_SERVICE_UNAVAILABLE);
                assertThat(error.getMessage()).doesNotContain("test-only-token", "127.0.0.1");
            });
    }
}
