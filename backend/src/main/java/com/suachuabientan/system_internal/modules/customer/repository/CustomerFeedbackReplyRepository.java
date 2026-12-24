package com.suachuabientan.system_internal.modules.customer.repository;

import com.suachuabientan.system_internal.modules.customer.entity.CustomerFeedbackReply;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.stereotype.Repository;

import java.util.Collection;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

@Repository
public interface CustomerFeedbackReplyRepository extends JpaRepository<CustomerFeedbackReply, UUID> {
    List<CustomerFeedbackReply> findByFeedbackIdAndIsDeletedFalseOrderByCreatedAtAsc(UUID feedbackId);

    List<CustomerFeedbackReply> findByFeedbackIdInAndIsDeletedFalseOrderByCreatedAtAsc(Collection<UUID> feedbackIds);

    Optional<CustomerFeedbackReply> findByIdAndFeedbackIdAndIsDeletedFalse(UUID id, UUID feedbackId);
}
