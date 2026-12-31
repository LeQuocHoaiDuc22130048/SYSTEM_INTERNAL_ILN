package com.suachuabientan.system_internal.modules.customer.repository;

import com.suachuabientan.system_internal.modules.customer.entity.SupportChatFaq;
import org.springframework.data.jpa.repository.JpaRepository;

import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface SupportChatFaqRepository extends JpaRepository<SupportChatFaq, UUID> {

    List<SupportChatFaq> findByIsDeletedFalseAndIsActiveTrueOrderByDisplayOrderAscCreatedAtAsc();

    List<SupportChatFaq> findByIsDeletedFalseOrderByDisplayOrderAscCreatedAtAsc();

    Optional<SupportChatFaq> findByIdAndIsDeletedFalse(UUID id);
}
