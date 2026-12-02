package com.suachuabientan.system_internal.modules.messaging.controller;

import com.suachuabientan.system_internal.common.exception.BusinessException;
import com.suachuabientan.system_internal.modules.messaging.repository.MessageRepository;
import com.suachuabientan.system_internal.modules.messaging.service.MessageMediaStorageService;
import com.suachuabientan.system_internal.security.model.CustomUserDetails;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.core.io.InputStreamResource;
import org.springframework.core.io.Resource;
import org.springframework.http.CacheControl;
import org.springframework.http.MediaType;
import org.springframework.http.ResponseEntity;
import org.springframework.security.core.annotation.AuthenticationPrincipal;
import org.springframework.web.bind.annotation.GetMapping;
import org.springframework.web.bind.annotation.PathVariable;
import org.springframework.web.bind.annotation.RequestMapping;
import org.springframework.web.bind.annotation.RestController;


@RestController
@org.springframework.security.access.prepost.PreAuthorize("hasAnyAuthority('MESSAGING_USE', 'CUSTOMER_PORTAL_VIEW') or hasRole('SUPER_ADMIN')")
@RequestMapping("/api/v1/message-media")
@RequiredArgsConstructor
public class MessageMediaController {
    private final MessageMediaStorageService messageMediaStorageService;
    private MessageRepository messageRepository;

    @Autowired(required = false)
    public void setMessageRepository(MessageRepository messageRepository) {
        this.messageRepository = messageRepository;
    }

    @GetMapping("/{storedName:.+}")
    public ResponseEntity<Resource> getMedia(
            @PathVariable String storedName,
            @AuthenticationPrincipal CustomUserDetails userDetails) {
        if (userDetails != null && !hasStaffMessagingAccess(userDetails)) {
            String mediaUrl = "/api/v1/message-media/" + storedName;
            if (messageRepository == null
                    || !messageRepository.existsVisibleMediaForUser(mediaUrl, userDetails.getUserId())) {
                throw new BusinessException("Khong co quyen truy cap tep dinh kem nay", 403);
            }
        }
        MessageMediaStorageService.DownloadedMedia media = messageMediaStorageService.load(storedName);
        return ResponseEntity.ok()
                .cacheControl(CacheControl.noStore())
                .contentLength(media.size())
                .contentType(media.contentType() != null && !media.contentType().isBlank()
                        ? MediaType.parseMediaType(media.contentType())
                        : MediaType.APPLICATION_OCTET_STREAM)
                .body(new InputStreamResource(media.stream()));
    }

    private boolean hasStaffMessagingAccess(CustomUserDetails userDetails) {
        return userDetails.getAuthorities().stream().anyMatch(auth ->
                "MESSAGING_USE".equals(auth.getAuthority()) || "ROLE_SUPER_ADMIN".equals(auth.getAuthority()));
    }
}
