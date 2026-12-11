package com.brightpath.dao;

import static org.junit.jupiter.api.Assertions.assertAll;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertSame;
import static org.junit.jupiter.api.Assertions.assertThrows;

import java.sql.SQLException;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

/** Needs no database: the connection factory is replaced with one that always fails. */
class ConnectionFailureTest {

    private final SQLException refused = new SQLException("connection refused", "08001");
    private final TutorDao tutors = new JdbcTutorDao(() -> {
        throw refused;
    });

    @DisplayName("A failed read keeps the cause and says what was attempted")
    @Test
    void failedReadKeepsTheCauseAndSaysWhatWasAttempted() {
        DataAccessException failure =
                assertThrows(DataAccessException.class, tutors::findAll);

        assertAll(
                () -> assertEquals("Listing tutors failed", failure.getMessage()),
                () -> assertSame(refused, failure.getCause()));
    }

    @DisplayName("A failed connection on write is not reported as a record in use")
    @Test
    void failedWriteIsNotMistakenForARecordInUse() {
        DataAccessException failure =
                assertThrows(DataAccessException.class, () -> tutors.delete(1));

        assertEquals(DataAccessException.class, failure.getClass());
    }
}
