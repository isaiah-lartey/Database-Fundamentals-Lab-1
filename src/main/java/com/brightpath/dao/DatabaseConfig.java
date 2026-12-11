package com.brightpath.dao;

/**
 * Connection settings read from the environment, so no password is ever committed.
 */
public record DatabaseConfig(String url, String user, String password) {

    public DatabaseConfig {
        requireValue("DB_URL", url);
        requireValue("DB_USER", user);
        requireValue("DB_PASSWORD", password);
    }

    public static DatabaseConfig fromEnvironment() {
        return new DatabaseConfig(
                System.getenv("DB_URL"),
                System.getenv("DB_USER"),
                System.getenv("DB_PASSWORD"));
    }

    private static void requireValue(String name, String value) {
        if (value == null || value.isBlank()) {
            throw new IllegalStateException(
                    name + " is not set. Copy .env.example to .env and load it first.");
        }
    }
}
