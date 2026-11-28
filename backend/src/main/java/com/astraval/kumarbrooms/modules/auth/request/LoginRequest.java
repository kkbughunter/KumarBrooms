package com.astraval.kumarbrooms.modules.auth.request;

import jakarta.validation.constraints.Email;
import jakarta.validation.constraints.NotBlank;
import lombok.Data;

@Data
public class LoginRequest {

    @NotBlank(message = "Organization code is required")
    private String orgCode;

    @Email(message = "Email must be a valid email address")
    private String email;

    private String password;

    @jakarta.validation.constraints.Pattern(regexp = "[0-9]{10,15}")
    private String phone;
    @jakarta.validation.constraints.Pattern(regexp = "[0-9]{6}")
    private String pin;

    @jakarta.validation.constraints.AssertTrue(message = "Provide email and password, or phone and six-digit PIN")
    public boolean isCredentialsValid() {
        return phone != null && pin != null && email == null && password == null
                || email != null && !email.isBlank() && password != null && !password.isBlank() && phone == null && pin == null;
    }
}
