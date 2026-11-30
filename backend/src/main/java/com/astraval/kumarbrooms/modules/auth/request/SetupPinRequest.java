package com.astraval.kumarbrooms.modules.auth.request;

import jakarta.validation.constraints.*;

public record SetupPinRequest(@NotBlank @Email String email,
                              @NotBlank String password,
                              @NotNull @Pattern(regexp="[0-9]{10,15}") String phone,
                              @NotNull @Pattern(regexp="[0-9]{6}") String pin) {}
