package com.brightpath.dao;

import static org.junit.jupiter.api.Assertions.assertAll;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.junit.jupiter.api.Assertions.assertThrows;

import com.brightpath.model.Student;
import java.util.ArrayList;
import java.util.List;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

/**
 * Integration tests against the seeded bright_path database (load .env first).
 * Each test removes the students it created, so the seed data is left unchanged.
 */
class JdbcStudentDaoTest {

    private static final int MISSING_ID = -1;

    private final StudentDao students = new JdbcStudentDao(
            new DriverManagerConnectionFactory(DatabaseConfig.fromEnvironment()));
    private final List<Integer> createdIds = new ArrayList<>();

    @AfterEach
    void removeCreatedStudents() {
        createdIds.forEach(id -> students.findById(id).ifPresent(s -> students.delete(s.id())));
    }

    @DisplayName("A created student can be read back by id, and starts active")
    @Test
    void createdStudentCanBeReadBackById() {
        Student created = createStudent("Test Student Create");

        Student found = students.findById(created.id()).orElseThrow();

        assertAll(
                () -> assertEquals("Test Student Create", found.name()),
                () -> assertTrue(found.active(), "a new student starts active"));
    }

    @DisplayName("Updating a student saves the new name")
    @Test
    void updateSavesNewName() {
        Student created = createStudent("Test Student Before");

        students.update(created.withName("Test Student After"));

        assertEquals("Test Student After", students.findById(created.id()).orElseThrow().name());
    }

    @DisplayName("Deactivating keeps the student row but marks it inactive")
    @Test
    void deactivateKeepsTheRowButMarksItInactive() {
        Student created = createStudent("Test Student Leaver");

        students.deactivate(created.id());

        assertFalse(students.findById(created.id()).orElseThrow().active());
    }

    @DisplayName("A student without history can be deleted")
    @Test
    void deleteRemovesStudentWithoutHistory() {
        Student created = createStudent("Test Student Delete");

        students.delete(created.id());

        assertTrue(students.findById(created.id()).isEmpty());
    }

    @DisplayName("Deleting a student with history is refused and the row survives")
    @Test
    void deleteOfStudentWithHistoryIsRefusedAndRowSurvives() {
        Student kojo = students.findByName("Kojo Mensah").getFirst();

        RecordInUseException refused =
                assertThrows(RecordInUseException.class, () -> students.delete(kojo.id()));

        assertAll(
                () -> assertTrue(refused.getMessage().contains("deactivate it instead")),
                () -> assertTrue(students.findById(kojo.id()).isPresent()));
    }

    @DisplayName("Updating a missing student is reported, not ignored")
    @Test
    void updateOfMissingStudentIsReportedNotIgnored() {
        Student ghost = new Student(MISSING_ID, "Nobody", true);

        RecordNotFoundException missing =
                assertThrows(RecordNotFoundException.class, () -> students.update(ghost));

        assertTrue(missing.getMessage().contains(String.valueOf(MISSING_ID)));
    }

    @DisplayName("A name containing SQL is treated as plain text")
    @Test
    void nameContainingSqlIsStoredAndMatchedAsPlainText() {
        String hostileName = "x' OR '1'='1";
        Student created = createStudent(hostileName);

        List<Student> exactMatch = students.findByName(hostileName);
        List<Student> injectionAttempt = students.findByName("' OR '1'='1");

        assertAll(
                () -> assertEquals(List.of(created), exactMatch),
                () -> assertTrue(injectionAttempt.isEmpty(), "must not return every student"));
    }

    @DisplayName("Listing all students includes a new student")
    @Test
    void findAllIncludesANewStudent() {
        Student created = createStudent("Test Student Listed");

        assertTrue(students.findAll().contains(created));
    }

    @DisplayName("Deleting a missing student is reported, not ignored")
    @Test
    void deleteOfMissingStudentIsReportedNotIgnored() {
        assertThrows(RecordNotFoundException.class, () -> students.delete(MISSING_ID));
    }

    @DisplayName("Deactivating a missing student is reported, not ignored")
    @Test
    void deactivateOfMissingStudentIsReportedNotIgnored() {
        assertThrows(RecordNotFoundException.class, () -> students.deactivate(MISSING_ID));
    }

    private Student createStudent(String name) {
        Student created = students.create(name);
        createdIds.add(created.id());
        return created;
    }
}
