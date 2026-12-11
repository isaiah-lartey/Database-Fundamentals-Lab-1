package com.brightpath.dao;

import java.sql.Connection;
import java.sql.SQLException;

/**
 * Hands out a fresh connection. The caller owns it and must close it
 * (try-with-resources). DAOs depend on this interface, not on DriverManager,
 * so tests and the demo can point them at any database.
 */
public interface ConnectionFactory {

    Connection open() throws SQLException;
}
