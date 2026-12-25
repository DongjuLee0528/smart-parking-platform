package com.smartparking.service.config;

import com.smartparking.auth.application.AuthService;
import com.smartparking.global.security.FirebaseAuthenticationFilter;
import com.smartparking.global.security.FirebaseTokenVerifier;
import com.smartparking.global.security.JsonAuthenticationEntryPoint;
import org.springframework.boot.test.context.TestConfiguration;
import org.springframework.context.annotation.Bean;

@TestConfiguration
public class FirebaseAuthenticationTestConfig {

    @Bean
    FirebaseAuthenticationFilter firebaseAuthenticationFilter(
        FirebaseTokenVerifier verifier,
        AuthService authService,
        JsonAuthenticationEntryPoint entryPoint
    ) {
        return new FirebaseAuthenticationFilter(verifier, authService, entryPoint);
    }
}
