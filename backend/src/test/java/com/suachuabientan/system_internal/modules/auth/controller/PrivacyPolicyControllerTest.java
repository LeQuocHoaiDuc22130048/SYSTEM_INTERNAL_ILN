package com.suachuabientan.system_internal.modules.auth.controller;

import com.suachuabientan.system_internal.common.util.JwtUtil;
import com.suachuabientan.system_internal.config.SecurityConfig;
import com.suachuabientan.system_internal.security.filter.JwtAuthFilter;
import com.suachuabientan.system_internal.security.service.UserDetailsServiceImpl;
import jakarta.servlet.FilterChain;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.context.annotation.Import;
import org.springframework.http.MediaType;
import org.springframework.test.web.servlet.MockMvc;
import org.springframework.test.web.servlet.MvcResult;

import static org.assertj.core.api.Assertions.assertThat;
import static org.hamcrest.Matchers.containsString;
import static org.hamcrest.Matchers.not;
import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.doAnswer;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.content;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.header;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@WebMvcTest(PrivacyPolicyController.class)
@Import(SecurityConfig.class)
class PrivacyPolicyControllerTest {

    @Autowired
    private MockMvc mvc;

    @MockBean
    private JwtAuthFilter jwtAuthFilter;

    @MockBean
    private UserDetailsServiceImpl userDetailsService;

    @MockBean
    private JwtUtil jwtUtil;

    @BeforeEach
    void setup() throws Exception {
        doAnswer(i -> {
            ((FilterChain) i.getArgument(2)).doFilter(i.getArgument(0), i.getArgument(1));
            return null;
        }).when(jwtAuthFilter).doFilter(any(), any(), any());
    }

    @Test
    void servesPrivacyPolicyHtmlPubliclyWithStrictCsp() throws Exception {
        mvc.perform(get("/privacy-policy"))
                .andExpect(status().isOk())
                .andExpect(content().contentType("text/html;charset=UTF-8"))
                .andExpect(header().string("Content-Security-Policy", containsString("style-src 'self' https://fonts.googleapis.com")))
                .andExpect(header().string("Content-Security-Policy", containsString("font-src 'self' https://fonts.gstatic.com")))
                .andExpect(header().string("Content-Security-Policy", not(containsString("unsafe-inline"))))
                .andExpect(content().string(containsString("/api/v1/privacy-policy/styles.css")))
                .andExpect(content().string(containsString("/api/v1/privacy-policy/app.js")))
                .andExpect(content().string(containsString("/api/v1/privacy-policy/app-icon.png")))
                .andExpect(content().string(containsString("App Store Review Guideline 5.1.1(v)")))
                .andExpect(content().string(not(containsString("<style>"))));
    }

    @Test
    void servesPrivacyPolicyStaticAssetsPublicly() throws Exception {
        mvc.perform(get("/api/v1/privacy-policy/styles.css"))
                .andExpect(status().isOk())
                .andExpect(content().contentType("text/css;charset=UTF-8"))
                .andExpect(content().string(containsString("--brand-navy")));

        mvc.perform(get("/api/v1/privacy-policy/app.js"))
                .andExpect(status().isOk())
                .andExpect(content().contentType("application/javascript;charset=UTF-8"))
                .andExpect(content().string(containsString("theme-toggle")));

        MvcResult iconResult = mvc.perform(get("/api/v1/privacy-policy/app-icon.png"))
                .andExpect(status().isOk())
                .andExpect(content().contentType(MediaType.IMAGE_PNG))
                .andReturn();
        byte[] pngBytes = iconResult.getResponse().getContentAsByteArray();
        assertThat(pngBytes.length).isGreaterThan(1000);
        assertThat(pngBytes[0]).isEqualTo((byte) 0x89);
        assertThat(pngBytes[1]).isEqualTo((byte) 'P');
        assertThat(pngBytes[2]).isEqualTo((byte) 'N');
        assertThat(pngBytes[3]).isEqualTo((byte) 'G');

        mvc.perform(get("/privacy-policy/app-icon.png"))
                .andExpect(status().isOk())
                .andExpect(content().contentType(MediaType.IMAGE_PNG));
    }
}
