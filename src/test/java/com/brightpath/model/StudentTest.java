package com.brightpath.model;

import static org.junit.jupiter.api.Assertions.assertThrows;
import static org.junit.jupiter.api.Assertions.assertTrue;

import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.params.ParameterizedTest;
import org.junit.jupiter.params.provider.NullSource;
import org.junit.jupiter.params.provider.ValueSource;

class StudentTest {

    @DisplayName("A blank student name is rejected before reaching the database")
    @ParameterizedTest
    @NullSource
    @ValueSource(strings = {"", "   "})
    void blankNameIsRejectedBeforeReachingTheDatabase(String blankName) {
        IllegalArgumentException rejected = assertThrows(IllegalArgumentException.class,
                () -> new Student(1, blankName, true));

        assertTrue(rejected.getMessage().contains("must not be blank"));
    }
}
