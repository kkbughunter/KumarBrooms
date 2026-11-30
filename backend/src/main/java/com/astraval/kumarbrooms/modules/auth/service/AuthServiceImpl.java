package com.astraval.kumarbrooms.modules.auth.service;

import com.astraval.kumarbrooms.common.exception.InvalidCredentialsException;
import com.astraval.kumarbrooms.common.exception.OrganizationNotFoundException;
import com.astraval.kumarbrooms.common.exception.UserAlreadyExistsException;
import com.astraval.kumarbrooms.common.util.JwtUtil;
import com.astraval.kumarbrooms.modules.auth.request.LoginRequest;
import com.astraval.kumarbrooms.modules.auth.request.RegisterRequest;
import com.astraval.kumarbrooms.modules.auth.response.AuthResult;
import com.astraval.kumarbrooms.modules.auth.response.AuthTokenPair;
import com.astraval.kumarbrooms.modules.organization.entity.Organization;
import com.astraval.kumarbrooms.modules.organization.repo.OrganizationRepository;
import com.astraval.kumarbrooms.modules.role.entity.Role;
import com.astraval.kumarbrooms.modules.role.repo.RoleRepository;
import com.astraval.kumarbrooms.modules.user.entity.User;
import com.astraval.kumarbrooms.modules.user.entity.UserDetail;
import com.astraval.kumarbrooms.modules.user.entity.UserRoleMap;
import com.astraval.kumarbrooms.modules.user.repo.UserDetailRepository;
import com.astraval.kumarbrooms.modules.user.repo.UserRepository;
import com.astraval.kumarbrooms.modules.user.repo.UserRoleMapRepository;
import lombok.RequiredArgsConstructor;
import org.springframework.security.crypto.password.PasswordEncoder;
import org.springframework.stereotype.Service;
import org.springframework.transaction.annotation.Transactional;

import java.util.List;
import java.util.UUID;

@Service
@RequiredArgsConstructor
public class AuthServiceImpl implements AuthService {

    private final UserRepository userRepository;
    private final UserDetailRepository userDetailRepository;
    private final OrganizationRepository organizationRepository;
    private final RoleRepository roleRepository;
    private final UserRoleMapRepository userRoleMapRepository;
    private final PasswordEncoder passwordEncoder;
    private final JwtUtil jwtUtil;

    @Override
    @Transactional
    public AuthResult register(RegisterRequest request) {
        if (organizationRepository.existsByOrgCode(request.getOrgCode())) {
            throw new UserAlreadyExistsException("Organization code '" + request.getOrgCode() + "' is already taken");
        }
        if (userDetailRepository.existsByEmail(request.getEmail())) {
            throw new UserAlreadyExistsException("Email is already registered");
        }

        Organization org = new Organization();
        org.setOrgName(request.getOrgName());
        org.setOrgCode(request.getOrgCode().toLowerCase());
        Organization savedOrg = organizationRepository.save(org);

        User user = new User();
        user.setOrg(savedOrg);
        if (request.getPin() != null) {
            if (userRepository.existsByLoginPhone(request.getPhone())) throw new UserAlreadyExistsException("Phone number is already assigned");
            user.setLoginPhone(request.getPhone());
        }
        user.setPasswordHash(passwordEncoder.encode(request.getPin() != null ? request.getPin() : request.getPassword()));
        User savedUser = userRepository.save(user);

        UserDetail detail = new UserDetail();
        detail.setUser(savedUser);
        detail.setFullName(request.getFullName());
        detail.setEmail(request.getEmail().toLowerCase());
        detail.setPhone(request.getPhone());
        detail.setGender(null);
        userDetailRepository.save(detail);

        Role adminRole = roleRepository.findById(Role.ADMIN_ID)
                .orElseThrow(() -> new IllegalStateException("ADMIN role not seeded"));
        UserRoleMap roleMap = new UserRoleMap();
        roleMap.setUser(savedUser);
        roleMap.setRole(adminRole);
        roleMap.setOrg(savedOrg);
        userRoleMapRepository.save(roleMap);

        List<String> roles = List.of(Role.ADMIN);
        String accessToken  = jwtUtil.generateAccessToken(savedUser.getUserId().toString(), savedOrg.getOrgId().toString(), roles, savedUser.getSessionVersion());
        String refreshToken = jwtUtil.generateRefreshToken(savedUser.getUserId().toString(), savedUser.getSessionVersion());

        return AuthResult.builder()
                .accessToken(accessToken)
                .refreshToken(refreshToken)
                .userId(savedUser.getUserId().toString())
                .orgId(savedOrg.getOrgId().toString())
                .orgCode(savedOrg.getOrgCode())
                .email(request.getEmail().toLowerCase())
                .fullName(request.getFullName())
                .phone(request.getPhone())
                .roles(roles)
                .build();
    }

    @Override
    @Transactional(noRollbackFor = InvalidCredentialsException.class)
    public AuthResult login(LoginRequest request) {
        boolean pinLogin = request.getPhone() != null;
        UserDetail detail;
        User user;
        if (pinLogin) {
            List<User> matches = userRepository.findForPhoneLogin(request.getPhone());
            if (matches.size() != 1) throw new InvalidCredentialsException("Invalid phone or PIN. Contact your admin if your phone is shared by accounts.");
            user = matches.getFirst();
            detail = userDetailRepository.findByUserId(user.getUserId()).orElseThrow(() -> new InvalidCredentialsException("Invalid phone or PIN"));
            if (user.getPinLockedUntil() != null && user.getPinLockedUntil().isAfter(java.time.LocalDateTime.now(java.time.ZoneOffset.UTC)))
                throw new InvalidCredentialsException("Too many failed attempts. Try again in 15 minutes or contact your admin.");
            if (user.getPinLockedUntil() != null) { user.setFailedPinAttempts(0); user.setPinLockedUntil(null); }
        } else {
            detail = userDetailRepository.findByEmail(request.getEmail().toLowerCase())
                    .orElseThrow(() -> new InvalidCredentialsException("Invalid email or password"));
            user = detail.getUser();
            // Employee PINs must not bypass the phone-login lockout through the legacy email path.
            if (user.getEmploymentType() != null || user.getLoginPhone() != null) throw new InvalidCredentialsException("Use phone and PIN login");
        }
        Organization org = user.getOrg();
        if (!org.getIsActive()) throw new InvalidCredentialsException("Organization is deactivated");
        if (request.getOrgCode() != null && !org.getOrgCode().equals(request.getOrgCode().toLowerCase())) {
            throw new InvalidCredentialsException("Invalid email or password");
        }

        if (!user.getIsActive()) {
            throw new InvalidCredentialsException("Account is deactivated");
        }

        if (!passwordEncoder.matches(pinLogin ? request.getPin() : request.getPassword(), user.getPasswordHash())) {
            if (pinLogin) {
                int failures = (user.getFailedPinAttempts() == null ? 0 : user.getFailedPinAttempts()) + 1;
                user.setFailedPinAttempts(failures);
                if (failures >= 5) user.setPinLockedUntil(java.time.LocalDateTime.now(java.time.ZoneOffset.UTC).plusMinutes(15));
                userRepository.save(user);
            }
            throw new InvalidCredentialsException(pinLogin ? "Invalid phone or PIN" : "Invalid email or password");
        }
        if (pinLogin) user.setFailedPinAttempts(0);

        List<String> roles = userRoleMapRepository
                .findActiveByUserIdAndOrgId(user.getUserId(), org.getOrgId())
                .stream().map(urm -> urm.getRole().getRoleName()).toList();

        String accessToken  = jwtUtil.generateAccessToken(user.getUserId().toString(), org.getOrgId().toString(), roles, user.getSessionVersion());
        String refreshToken = jwtUtil.generateRefreshToken(user.getUserId().toString(), user.getSessionVersion());

        return AuthResult.builder()
                .accessToken(accessToken)
                .refreshToken(refreshToken)
                .userId(user.getUserId().toString())
                .orgId(org.getOrgId().toString())
                .orgCode(org.getOrgCode())
                .email(detail.getEmail())
                .fullName(detail.getFullName())
                .gender(detail.getGender())
                .phone(detail.getPhone())
                .roles(roles)
                .build();
    }

    @Override
    @Transactional(noRollbackFor = InvalidCredentialsException.class)
    public AuthResult setupPin(com.astraval.kumarbrooms.modules.auth.request.SetupPinRequest request) {
        UserDetail detail = userDetailRepository.findByEmail(request.email().toLowerCase())
                .orElseThrow(() -> new InvalidCredentialsException("Invalid credentials"));
        User user = userRepository.lockEmployee(detail.getUserId(), detail.getUser().getOrg().getOrgId()).orElseThrow();
        if (user.getEmploymentType() != null || user.getLoginPhone() != null || !user.getIsActive() || !user.getOrg().getIsActive())
            throw new InvalidCredentialsException("Use phone and PIN login");
        var now = java.time.LocalDateTime.now(java.time.ZoneOffset.UTC);
        if (user.getPinLockedUntil() != null && user.getPinLockedUntil().isAfter(now))
            throw new InvalidCredentialsException("Try again in 15 minutes");
        if (!passwordEncoder.matches(request.password(), user.getPasswordHash())) {
            int attempts = (user.getPinLockedUntil() != null ? 0 : user.getFailedPinAttempts() == null ? 0 : user.getFailedPinAttempts()) + 1;
            user.setFailedPinAttempts(attempts);
            user.setPinLockedUntil(attempts >= 5 ? now.plusMinutes(15) : null);
            throw new InvalidCredentialsException("Invalid credentials");
        }
        if (userRepository.existsByLoginPhone(request.phone())) throw new UserAlreadyExistsException("Phone number is already assigned");
        user.setLoginPhone(request.phone()); user.setPasswordHash(passwordEncoder.encode(request.pin()));
        user.setSessionVersion(UUID.randomUUID().toString());
        user.setFailedPinAttempts(0); user.setPinLockedUntil(null); detail.setPhone(request.phone());
        userRepository.saveAndFlush(user);
        LoginRequest login = new LoginRequest(); login.setPhone(request.phone()); login.setPin(request.pin());
        return login(login);
    }

    @Override
    @Transactional(readOnly = true)
    public AuthTokenPair refreshTokens(String refreshToken) {
        if (!jwtUtil.isTokenValid(refreshToken) || !jwtUtil.isRefreshToken(refreshToken)) {
            throw new InvalidCredentialsException("Invalid or expired refresh token");
        }

        String userId = jwtUtil.extractUserId(refreshToken);
        UUID uid;
        try {
            uid = UUID.fromString(userId);
        } catch (IllegalArgumentException e) {
            throw new InvalidCredentialsException("Invalid refresh token");
        }

        User user = userRepository.findById(uid)
                .orElseThrow(() -> new InvalidCredentialsException("User not found"));

        if (!java.util.Objects.equals(user.getSessionVersion(), jwtUtil.extractSessionVersion(refreshToken)))
            throw new InvalidCredentialsException("PIN changed. Sign in with your new PIN.");
        if (!user.getIsActive() || !user.getOrg().getIsActive()) {
            throw new InvalidCredentialsException("Account is deactivated");
        }

        String orgId = user.getOrg().getOrgId().toString();
        List<String> roles = userRoleMapRepository
                .findActiveByUserId(uid)
                .stream().map(urm -> urm.getRole().getRoleName()).toList();

        String newAccessToken  = jwtUtil.generateAccessToken(userId, orgId, roles, user.getSessionVersion());
        String newRefreshToken = jwtUtil.generateRefreshToken(userId, user.getSessionVersion());

        return AuthTokenPair.builder()
                .accessToken(newAccessToken)
                .refreshToken(newRefreshToken)
                .build();
    }
}
