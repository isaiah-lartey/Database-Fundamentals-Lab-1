package com.brightpath.dao;

import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.CsvSource;

class DatabaseConfigTest {

    @DisplayName("A missing database setting is named in the error")
    @ParameterizedTest
    @CsvSource({
        ", user, secret, DB_URL",
        "url, ' ', secret, DB_USER",
        "url, user, , DB_PASSWORD"
    })
    void missingSettingIsNamedInTheError(String url, String user, String password, String name) {
        IllegalStateException rejected = assertThrows(IllegalStateException.class,
                () -> new DatabaseConfig(url, user, password));

        assertTrue(rejected.getMessage().startsWith(name));
    }
}
