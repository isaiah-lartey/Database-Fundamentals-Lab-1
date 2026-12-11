package com.brightpath.dao;

import java.sql.SQLException;

/**
 * Turns a SQLException into the exception the caller can act on.
 */
final class SqlFailures {

    /** PostgreSQL SQLSTATE for foreign_key_violation (raised by ON DELETE RESTRICT). */
    private static final String FOREIGN_KEY_VIOLATION = "23503";

    private SqlFailures() {
    }

    static DataAccessException translate(String attempted, SQLException cause) {
        if (FOREIGN_KEY_VIOLATION.equals(cause.getSQLState())) {
            return new RecordInUseException(attempted, cause);
        }
        return new DataAccessException(attempted + " failed", cause);
    }
}
