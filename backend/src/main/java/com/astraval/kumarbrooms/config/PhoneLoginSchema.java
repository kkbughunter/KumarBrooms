package com.astraval.kumarbrooms.config;

import lombok.RequiredArgsConstructor;
import org.springframework.boot.ApplicationArguments;
import org.springframework.boot.ApplicationRunner;
import org.springframework.jdbc.core.JdbcTemplate;
import org.springframework.stereotype.Component;

/** Fail startup instead of silently serving ambiguous phone-only accounts after a legacy upgrade. */
@Component @RequiredArgsConstructor
public class PhoneLoginSchema implements ApplicationRunner {
    private final JdbcTemplate jdbc;
    @Override public void run(ApplicationArguments args) {
        Integer duplicates = jdbc.queryForObject("select count(*) from (select login_phone from users where login_phone is not null group by login_phone having count(*) > 1) duplicates", Integer.class);
        if (duplicates != null && duplicates > 0)
            throw new IllegalStateException("Phone-only login requires unique account phone numbers. Resolve existing duplicates before starting; see README upgrade instructions.");
        jdbc.execute("create unique index if not exists users_login_phone_global on users(login_phone)");
    }
}
