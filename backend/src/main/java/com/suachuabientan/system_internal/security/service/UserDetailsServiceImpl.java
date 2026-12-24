package com.suachuabientan.system_internal.security.service;

import com.suachuabientan.system_internal.modules.auth.entity.UserEntity;
import com.suachuabientan.system_internal.modules.auth.repository.UserRepository;
import com.suachuabientan.system_internal.modules.auth.service.RbacService;
import com.suachuabientan.system_internal.security.model.CustomUserDetails;
import lombok.RequiredArgsConstructor;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.security.core.userdetails.UserDetails;
import org.springframework.security.core.userdetails.UserDetailsService;
import org.springframework.security.core.userdetails.UsernameNotFoundException;
import org.springframework.stereotype.Service;

@Service
@RequiredArgsConstructor
public class UserDetailsServiceImpl implements UserDetailsService {
    private final UserRepository userRepository;
    private final RbacService rbacService;

    private AuthCacheService authCacheService;

    @Autowired(required = false)
    public void setAuthCacheService(AuthCacheService authCacheService) {
        this.authCacheService = authCacheService;
    }

    @Override
    public UserDetails loadUserByUsername(String username) throws UsernameNotFoundException {
        if (authCacheService != null) {
            CustomUserDetails cached = authCacheService.getUserDetails(username);
            if (cached != null) {
                return cached;
            }
        }

        UserEntity user = userRepository.findByUsernameAndIsDeletedFalse(username)
                .orElseThrow(() -> new UsernameNotFoundException("Không tìm thấy người dùng: " + username));

        CustomUserDetails details = new CustomUserDetails(
                user,
                rbacService.getRoleCodes(user.getId()),
                rbacService.getPermissionCodes(user.getId()));
        if (authCacheService != null) {
            authCacheService.putUserDetails(details);
        }
        return details;
    }
}
