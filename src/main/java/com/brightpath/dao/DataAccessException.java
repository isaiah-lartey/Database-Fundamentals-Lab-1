package com.brightpath.dao;

/**
 * A database operation failed. Always carries the original SQLException as its cause
 * and says what was being attempted.
 */
public class DataAccessException extends RuntimeException {

    public DataAccessException(String attempted, Throwable cause) {
        super(attempted, cause);
    }

    public DataAccessException(String message) {
        super(message);
    }
}
