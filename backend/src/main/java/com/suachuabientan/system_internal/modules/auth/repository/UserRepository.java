package com.suachuabientan.system_internal.modules.auth.repository;

import com.suachuabientan.system_internal.modules.auth.enums.UserStatus;
import com.suachuabientan.system_internal.modules.auth.enums.UserRole;
import com.suachuabientan.system_internal.modules.auth.entity.UserEntity;
import org.springframework.data.domain.Page;
import org.springframework.data.domain.Pageable;
import org.springframework.data.jpa.repository.JpaRepository;
import org.springframework.data.jpa.repository.Modifying;
import org.springframework.data.jpa.repository.Query;
import org.springframework.data.repository.query.Param;

import java.util.Collection;
import java.time.Instant;
import java.util.List;
import java.util.Optional;
import java.util.UUID;

public interface UserRepository extends JpaRepository<UserEntity, UUID> {
    /** Serialize field-work mutations for one employee, including first-time inserts. */
    @org.springframework.data.jpa.repository.Lock(jakarta.persistence.LockModeType.PESSIMISTIC_WRITE)
    @Query("select u from UserEntity u where u.id = :id and u.isDeleted = false")
    Optional<UserEntity> findForFieldWorkUpdate(@Param("id") UUID id);

    Optional<UserEntity> findByUsernameAndIsDeletedFalse(String username);

    Optional<UserEntity> findByGoogleSubAndIsDeletedFalse(String googleSub);

    List<UserEntity> findByRoleInAndStatusAndIsDeletedFalse(
            Collection<UserRole> role, UserStatus status);

    List<UserEntity> findByStatusAndFaceEnrolledTrueAndFaceEncodingIsNotNullAndIsDeletedFalse(UserStatus status);

    List<UserEntity> findByUpdatedAtAfter(Instant updatedAt);

    Optional<UserEntity> findByIdAndIsDeletedFalse(UUID id);

    boolean existsByUsername(String username);

    boolean existsByUsernameAndIsDeletedFalse(String username);

    boolean existsByEmployeeCodeAndIsDeletedFalse(String employeeCode);

    boolean existsByEmployeeCode(String employeeCode);

    /**
     * Danh sách user đang chờ duyệt — chỉ ADMIN/MANAGER mới xem được (SEC-03).
     */
    Page<UserEntity> findByStatusAndIsDeletedFalse(UserStatus status, Pageable pageable);

    List<UserEntity> findByStatusAndIsDeletedFalse(UserStatus status);

    /**
     * Tìm kiếm nhân viên theo tên hoặc mã nhân viên.
     */
    @Query("""
            
            SELECT u FROM UserEntity u
               WHERE u.isDeleted = false
                 AND cast(u.role as String) NOT IN ('SUPER_ADMIN', 'ADMIN', 'CUSTOMER')
                 AND (
                   COALESCE(TRIM(:keyword), '') = ''
                   OR LOWER(u.fullName) LIKE LOWER(CONCAT('%', TRIM(:keyword), '%'))
                   OR LOWER(u.employeeCode) LIKE LOWER(CONCAT('%', TRIM(:keyword), '%'))
                 )
            """)
    Page<UserEntity> searchUsers(@Param("keyword") String keyword, Pageable pageable);

    /** Account management includes internal accounts only; customer portal accounts are managed under customers. */
    @Query("""
            SELECT u FROM UserEntity u
               WHERE u.isDeleted = false
                 AND cast(u.role as String) <> 'CUSTOMER'
                 AND (
                   COALESCE(TRIM(:keyword), '') = ''
                   OR LOWER(u.fullName) LIKE LOWER(CONCAT('%', TRIM(:keyword), '%'))
                   OR LOWER(u.employeeCode) LIKE LOWER(CONCAT('%', TRIM(:keyword), '%'))
                   OR LOWER(u.username) LIKE LOWER(CONCAT('%', TRIM(:keyword), '%'))
                 )
            """)
    Page<UserEntity> searchAccounts(@Param("keyword") String keyword, Pageable pageable);

    @Query("""
            SELECT u FROM UserEntity u
               WHERE u.isDeleted = false
                 AND cast(u.role as String) <> 'CUSTOMER'
                 AND (
                   COALESCE(TRIM(:role), '') = ''
                   OR UPPER(cast(u.role as String)) = UPPER(TRIM(:role))
                 )
                 AND (
                   COALESCE(TRIM(:keyword), '') = ''
                   OR LOWER(u.fullName) LIKE LOWER(CONCAT('%', TRIM(:keyword), '%'))
                   OR LOWER(u.employeeCode) LIKE LOWER(CONCAT('%', TRIM(:keyword), '%'))
                   OR LOWER(u.username) LIKE LOWER(CONCAT('%', TRIM(:keyword), '%'))
                 )
            """)
    Page<UserEntity> searchAccountsByRole(
            @Param("keyword") String keyword,
            @Param("role") String role,
            Pageable pageable
    );


    @Query("""
            SELECT MAX(CAST(SUBSTRING(u.employeeCode, LENGTH(:prefix) + 1) AS integer))
            FROM UserEntity u
            WHERE u.employeeCode LIKE CONCAT(:prefix, '%')
              AND u.isDeleted = false
            """)
    Optional<Integer> findMaxSequenceByPrefix(@Param("prefix") String prefix);

    @Modifying
    @Query("UPDATE UserEntity u SET u.deviceToken = null WHERE u.deviceToken IN :tokens")
    int clearDeviceTokens(@Param("tokens") Collection<String> tokens);
}
