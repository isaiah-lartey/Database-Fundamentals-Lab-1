package com.brightpath.dao;

import java.sql.Connection;
import java.sql.DriverManager;
import java.sql.SQLException;

public final class DriverManagerConnectionFactory implements ConnectionFactory {

    private final DatabaseConfig config;

    public DriverManagerConnectionFactory(DatabaseConfig config) {
        this.config = config;
    }

    @Override
    public Connection open() throws SQLException {
        return DriverManager.getConnection(config.url(), config.user(), config.password());
    }
}
