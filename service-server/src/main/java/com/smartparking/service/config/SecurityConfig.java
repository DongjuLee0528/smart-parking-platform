
package com.smartparking.service.config;

import com.smartparking.global.security.FirebaseAuthenticationFilter;
import com.smartparking.global.security.JsonAccessDeniedHandler;
import com.smartparking.global.security.JsonAuthenticationEntryPoint;
import org.springframework.beans.factory.ObjectProvider;
import org.springframework.context.annotation.Bean;
import org.springframework.context.annotation.Configuration;
import org.springframework.http.HttpMethod;
import org.springframework.security.config.annotation.web.builders.HttpSecurity;
import org.springframework.security.config.http.SessionCreationPolicy;
import org.springframework.security.web.SecurityFilterChain;
import org.springframework.security.web.authentication.UsernamePasswordAuthenticationFilter;

@Configuration
public class SecurityConfig {

    @Bean
    SecurityFilterChain securityFilterChain(
        HttpSecurity http,
        ObjectProvider<FirebaseAuthenticationFilter> firebaseFilterProvider,
        JsonAuthenticationEntryPoint authenticationEntryPoint,
        JsonAccessDeniedHandler accessDeniedHandler
    ) throws Exception {

        http
            .csrf(csrf -> csrf.disable())
            .sessionManagement(session ->
                session.sessionCreationPolicy(SessionCreationPolicy.STATELESS))
            .authorizeHttpRequests(auth -> auth
                .requestMatchers(
                    "/actuator/health/**",
                    "/actuator/info",
                    "/v3/api-docs/**",
                    "/scalar/**"
                ).permitAll()
                .requestMatchers(
                    HttpMethod.POST,
                    "/internal/v1/occupancy-results"
                ).permitAll()
                .requestMatchers("/api/v1/admin/**").hasRole("ADMIN")
                .anyRequest().authenticated()
            )
            .exceptionHandling(exceptions -> exceptions
                .authenticationEntryPoint(authenticationEntryPoint)
                .accessDeniedHandler(accessDeniedHandler)
            );

        FirebaseAuthenticationFilter firebaseFilter =
            firebaseFilterProvider.getIfAvailable();

        if (firebaseFilter != null) {
            http.addFilterBefore(
                firebaseFilter,
                UsernamePasswordAuthenticationFilter.class
            );
        }

        return http.build();
    }
}
