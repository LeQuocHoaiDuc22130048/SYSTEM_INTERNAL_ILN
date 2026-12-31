package com.suachuabientan.system_internal.modules.auth.controller;

import io.swagger.v3.oas.annotations.Operation;
import io.swagger.v3.oas.annotations.tags.Tag;
import org.springframework.core.io.ClassPathResource;
import org.springframework.http.CacheControl;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;

import java.io.IOException;
import java.io.UncheckedIOException;
import java.nio.charset.StandardCharsets;
import java.util.concurrent.TimeUnit;

@RestController
@RequestMapping
@Tag(name = "Privacy Policy", description = "Chinh sach bao mat ung dung")
public class PrivacyPolicyController {

    private static final MediaType TEXT_HTML_UTF8 = MediaType.parseMediaType("text/html;charset=UTF-8");
    private static final MediaType TEXT_CSS_UTF8 = MediaType.parseMediaType("text/css;charset=UTF-8");
    private static final MediaType APPLICATION_JS_UTF8 = MediaType.parseMediaType("application/javascript;charset=UTF-8");

    private final String htmlContent;
    private final String cssContent;
    private final String jsContent;
    private final byte[] appIconPng;

    public PrivacyPolicyController() {
        this.htmlContent = loadTextResource("privacy-policy/index.html");
        this.cssContent = loadTextResource("privacy-policy/styles.css");
        this.jsContent = loadTextResource("privacy-policy/app.js");
        this.appIconPng = loadBinaryResource("privacy-policy/app-icon.png");
    }

    @GetMapping(value = {"/privacy-policy", "/api/v1/privacy-policy"}, produces = "text/html;charset=UTF-8")
    @Operation(summary = "Xem chinh sach bao mat cua ung dung System Inverter Likenew")
    public ResponseEntity<String> getPrivacyPolicy() {
        return ResponseEntity.ok()
                .contentType(TEXT_HTML_UTF8)
                .cacheControl(CacheControl.noCache())
                .body(htmlContent);
    }

    @GetMapping(value = {"/privacy-policy/styles.css", "/api/v1/privacy-policy/styles.css"}, produces = "text/css;charset=UTF-8")
    public ResponseEntity<String> getStylesheet() {
        return ResponseEntity.ok()
                .contentType(TEXT_CSS_UTF8)
                .cacheControl(CacheControl.maxAge(1, TimeUnit.HOURS).cachePublic())
                .body(cssContent);
    }

    @GetMapping(value = {"/privacy-policy/app.js", "/api/v1/privacy-policy/app.js"}, produces = "application/javascript;charset=UTF-8")
    public ResponseEntity<String> getScript() {
        return ResponseEntity.ok()
                .contentType(APPLICATION_JS_UTF8)
                .cacheControl(CacheControl.maxAge(1, TimeUnit.HOURS).cachePublic())
                .body(jsContent);
    }

    @GetMapping(value = {"/privacy-policy/app-icon.png", "/api/v1/privacy-policy/app-icon.png"}, produces = MediaType.IMAGE_PNG_VALUE)
    public ResponseEntity<byte[]> getAppIcon() {
        return ResponseEntity.ok()
                .contentType(MediaType.IMAGE_PNG)
                .cacheControl(CacheControl.maxAge(1, TimeUnit.DAYS).cachePublic())
                .body(appIconPng);
    }

    private static String loadTextResource(String path) {
        ClassPathResource resource = new ClassPathResource(path);
        try {
            return resource.getContentAsString(StandardCharsets.UTF_8);
        } catch (IOException ex) {
            throw new UncheckedIOException("Failed to load privacy policy resource: " + path, ex);
        }
    }

    private static byte[] loadBinaryResource(String path) {
        ClassPathResource resource = new ClassPathResource(path);
        try {
            return resource.getContentAsByteArray();
        } catch (IOException ex) {
            throw new UncheckedIOException("Failed to load privacy policy binary resource: " + path, ex);
        }
    }
}
