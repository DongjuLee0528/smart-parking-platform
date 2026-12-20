package com.smartparking.aiintegration.infrastructure;

import static org.assertj.core.api.Assertions.*;

import com.fasterxml.jackson.databind.json.JsonMapper;
import com.smartparking.camera.application.CameraException;
import com.smartparking.global.error.ErrorCode;
import com.sun.net.httpserver.HttpServer;
import java.net.InetSocketAddress;
import java.nio.charset.StandardCharsets;
import java.util.concurrent.atomic.AtomicReference;
import org.junit.jupiter.api.Test;

class AiParkingSpaceCandidateClientTest {
    @Test
    void sendsSavedJpegWithTokenAndReadsNormalizedCandidates() throws Exception {
        var auth = new AtomicReference<String>();
        var body = new AtomicReference<byte[]>();
        var server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        server.createContext("/internal/v1/parking-space-candidates/generate", exchange -> {
            auth.set(exchange.getRequestHeaders().getFirst("Authorization"));
            body.set(exchange.getRequestBody().readAllBytes());
            var json = """
                {"width":32,"height":16,"candidates":[{"kind":"LINE","points":[{"x":0.1,"y":0.2},{"x":0.8,"y":0.9}]}]}
                """.getBytes(StandardCharsets.UTF_8);
            exchange.sendResponseHeaders(200, json.length);
            exchange.getResponseBody().write(json);
            exchange.close();
        });
        server.start();
        try {
            var client = new AiParkingSpaceCandidateClient(
                "http://127.0.0.1:" + server.getAddress().getPort(), "test-only-token",
                JsonMapper.builder().findAndAddModules().build());
            var jpeg = new byte[]{(byte) 0xff, (byte) 0xd8, (byte) 0xff, (byte) 0xd9};
            var result = client.generate(jpeg, 32, 16);
            assertThat(result.candidates()).hasSize(1);
            assertThat(result.candidates().get(0).points().get(0).x()).isEqualTo(0.1);
            assertThat(auth.get()).isEqualTo("Bearer test-only-token");
            assertThat(body.get()).isEqualTo(jpeg);
        } finally {
            server.stop(0);
        }
    }

    @Test
    void rejectsMissingTokenAndUnavailableAi() {
        var mapper = JsonMapper.builder().findAndAddModules().build();
        for (var token : new String[]{"", "test-only-token"}) {
            var client = new AiParkingSpaceCandidateClient("http://127.0.0.1:1", token, mapper);
            assertThatThrownBy(() -> client.generate(new byte[]{1}, 32, 16))
                .isInstanceOfSatisfying(CameraException.class, error -> {
                    assertThat(error.getCode()).isEqualTo(ErrorCode.AI_SERVICE_UNAVAILABLE);
                    assertThat(error.getMessage()).doesNotContain(token.isEmpty() ? "127.0.0.1" : token);
                });
        }
    }

    @Test
    void rejectsOutOfRangeAiCoordinates() throws Exception {
        var server = HttpServer.create(new InetSocketAddress("127.0.0.1", 0), 0);
        server.createContext("/internal/v1/parking-space-candidates/generate", exchange -> {
            var json = """
                {"width":32,"height":16,"candidates":[{"kind":"LINE","points":[{"x":1.2,"y":0.2},{"x":0.8,"y":0.9}]}]}
                """.getBytes(StandardCharsets.UTF_8);
            exchange.sendResponseHeaders(200, json.length);
            exchange.getResponseBody().write(json);
            exchange.close();
        });
        server.start();
        try {
            var client = new AiParkingSpaceCandidateClient(
                "http://127.0.0.1:" + server.getAddress().getPort(), "test-only-token",
                JsonMapper.builder().findAndAddModules().build());
            assertThatThrownBy(() -> client.generate(new byte[]{1}, 32, 16))
                .isInstanceOfSatisfying(CameraException.class,
                    error -> assertThat(error.getCode()).isEqualTo(ErrorCode.AI_SERVICE_UNAVAILABLE));
        } finally {
            server.stop(0);
        }
    }
}
