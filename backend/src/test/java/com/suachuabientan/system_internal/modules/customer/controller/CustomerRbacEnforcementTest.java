package com.suachuabientan.system_internal.modules.customer.controller;

import com.suachuabientan.system_internal.common.util.JwtUtil;
import com.suachuabientan.system_internal.config.SecurityConfig;
import com.suachuabientan.system_internal.modules.customer.dto.CustomerFeedbackResponse;
import com.suachuabientan.system_internal.modules.customer.dto.CustomerRepairRequestResponse;
import com.suachuabientan.system_internal.modules.customer.dto.PortalSupportConfigResponse;
import com.suachuabientan.system_internal.modules.customer.enums.CustomerRepairRequestStatus;
import com.suachuabientan.system_internal.modules.customer.service.CustomerFeedbackService;
import com.suachuabientan.system_internal.modules.customer.service.CustomerRepairRequestService;
import com.suachuabientan.system_internal.modules.customer.service.PortalSupportConfigService;
import com.suachuabientan.system_internal.security.filter.JwtAuthFilter;
import com.suachuabientan.system_internal.security.service.UserDetailsServiceImpl;
import jakarta.servlet.FilterChain;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.boot.test.autoconfigure.web.servlet.WebMvcTest;
import org.springframework.boot.test.mock.mockito.MockBean;
import org.springframework.context.annotation.Import;
import org.springframework.data.domain.Page;
import org.springframework.http.MediaType;
import org.springframework.security.test.context.support.WithMockUser;
import org.springframework.test.web.servlet.MockMvc;

import java.util.Map;
import java.util.UUID;

import static org.mockito.ArgumentMatchers.any;
import static org.mockito.Mockito.doAnswer;
import static org.mockito.Mockito.verifyNoInteractions;
import static org.mockito.Mockito.when;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.get;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.patch;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.post;
import static org.springframework.test.web.servlet.request.MockMvcRequestBuilders.put;
import static org.springframework.test.web.servlet.result.MockMvcResultMatchers.status;

@WebMvcTest({
        CustomerRepairRequestController.class,
        CustomerFeedbackController.class,
        PortalSupportAdminController.class
})
@Import(SecurityConfig.class)
class CustomerRbacEnforcementTest {

    @Autowired
    MockMvc mvc;

    @MockBean
    CustomerRepairRequestService repairRequestService;
    @MockBean
    CustomerFeedbackService feedbackService;
    @MockBean
    PortalSupportConfigService portalSupportConfigService;
    @MockBean
    JwtAuthFilter jwtAuthFilter;
    @MockBean
    UserDetailsServiceImpl users;
    @MockBean
    JwtUtil jwtUtil;

    @BeforeEach
    void setup() throws Exception {
        doAnswer(invocation -> {
            ((FilterChain) invocation.getArgument(2)).doFilter(
                    invocation.getArgument(0), invocation.getArgument(1));
            return null;
        }).when(jwtAuthFilter).doFilter(any(), any(), any());
    }

    @Test
    @WithMockUser(authorities = "REPAIR_VIEW")
    void repairViewAloneCannotListCustomerRepairRequests() throws Exception {
        mvc.perform(get("/api/v1/customers/repair-requests")).andExpect(status().isForbidden());
        mvc.perform(get("/api/v1/customers/repair-requests/summary")).andExpect(status().isForbidden());
        verifyNoInteractions(repairRequestService);
    }

    @Test
    @WithMockUser(authorities = "CUSTOMER_VIEW")
    void customerViewCanListRepairRequestsButCannotReview() throws Exception {
        when(repairRequestService.searchRequests(any(), any(), any(), any(), any())).thenReturn(Page.empty());
        mvc.perform(get("/api/v1/customers/repair-requests")).andExpect(status().isOk());
        mvc.perform(post("/api/v1/customers/repair-requests/" + UUID.randomUUID() + "/review")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"approved\":false,\"rejectionReason\":\"Không hợp lệ\"}"))
                .andExpect(status().isForbidden());
    }

    @Test
    @WithMockUser(roles = "MANAGER")
    void managerRoleAloneCannotReviewRepairRequestOrConfigurePortalSupport() throws Exception {
        mvc.perform(post("/api/v1/customers/repair-requests/" + UUID.randomUUID() + "/review")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"approved\":false,\"rejectionReason\":\"Test\"}"))
                .andExpect(status().isForbidden());
        mvc.perform(get("/api/v1/admin/portal-config")).andExpect(status().isForbidden());
        verifyNoInteractions(repairRequestService, portalSupportConfigService);
    }

    @Test
    @WithMockUser(authorities = "CUSTOMER_REQUEST_REVIEW")
    void customerRequestReviewCanReviewRepairRequestAndManageFeedback() throws Exception {
        UUID id = UUID.randomUUID();
        when(repairRequestService.reviewRequest(any(), any(), any())).thenReturn(
                new CustomerRepairRequestResponse(
                        id, "RQ-001", UUID.randomUUID(), UUID.randomUUID(), "KH", "090", "Inv", "AC", "SN",
                        "Fault", java.util.List.of(), "NORMAL", false,
                        CustomerRepairRequestStatus.REJECTED, "Đã từ chối",
                        null, null, null, null, "Test", null, null, null, null));
        when(feedbackService.updateStatus(any(), any())).thenReturn(
                CustomerFeedbackResponse.builder().id(id).status("RESOLVED").build());

        mvc.perform(post("/api/v1/customers/repair-requests/" + id + "/review")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"approved\":false,\"rejectionReason\":\"Test\"}"))
                .andExpect(status().isOk());

        mvc.perform(patch("/api/v1/customers/feedbacks/" + id + "/status")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"status\":\"RESOLVED\"}"))
                .andExpect(status().isOk());
    }

    @Test
    @WithMockUser(authorities = "CUSTOMER_UPDATE")
    void customerUpdateAloneCannotReviewRepairRequestOrManageFeedback() throws Exception {
        UUID id = UUID.randomUUID();
        mvc.perform(post("/api/v1/customers/repair-requests/" + id + "/review")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"approved\":false,\"rejectionReason\":\"Test\"}"))
                .andExpect(status().isForbidden());
        mvc.perform(patch("/api/v1/customers/feedbacks/" + id + "/status")
                        .contentType(MediaType.APPLICATION_JSON)
                        .content("{\"status\":\"RESOLVED\"}"))
                .andExpect(status().isForbidden());
        verifyNoInteractions(repairRequestService, feedbackService);
    }

    @Test
    @WithMockUser(authorities = "CUSTOMER_ACCOUNT_MANAGE")
    void customerAccountManageCanAccessPortalSupportConfig() throws Exception {
        when(portalSupportConfigService.getSupportConfig()).thenReturn(
                PortalSupportConfigResponse.builder().hotlineNumber("0901234567").build());
        mvc.perform(get("/api/v1/admin/portal-config")).andExpect(status().isOk());
    }
}
