package com.brightpath.dao;

import static org.junit.jupiter.api.Assertions.assertAll;
import static org.junit.jupiter.api.Assertions.assertEquals;
import static org.junit.jupiter.api.Assertions.assertFalse;
import static org.junit.jupiter.api.Assertions.assertTrue;
import static org.junit.jupiter.api.Assertions.assertThrows;

import com.brightpath.model.Tutor;
import java.util.ArrayList;
import java.util.List;
import org.junit.jupiter.api.AfterEach;
import org.junit.jupiter.api.DisplayName;
import org.junit.jupiter.api.Test;

/**
 * Integration tests against the seeded bright_path database (load .env first).
 * Each test removes the tutors it created, so the seed data is left unchanged.
 */
class JdbcTutorDaoTest {

    private static final int MISSING_ID = -1;

    private final TutorDao tutors = new JdbcTutorDao(
            new DriverManagerConnectionFactory(DatabaseConfig.fromEnvironment()));
    private final List<Integer> createdIds = new ArrayList<>();

    @AfterEach
    void removeCreatedTutors() {
        createdIds.forEach(id -> tutors.findById(id).ifPresent(t -> tutors.delete(t.id())));
    }

    @DisplayName("A created tutor can be read back by id, and starts active")
    @Test
    void createdTutorCanBeReadBackById() {
        Tutor created = createTutor("Test Tutor Create");

        Tutor found = tutors.findById(created.id()).orElseThrow();

        assertAll(
                () -> assertEquals("Test Tutor Create", found.name()),
                () -> assertTrue(found.active(), "a new tutor starts active"));
    }

    @DisplayName("Updating a tutor saves the new name")
    @Test
    void updateSavesNewName() {
        Tutor created = createTutor("Test Tutor Before");

        tutors.update(created.withName("Test Tutor After"));

        assertEquals("Test Tutor After", tutors.findById(created.id()).orElseThrow().name());
    }

    @DisplayName("Deactivating keeps the tutor row but marks it inactive")
    @Test
    void deactivateKeepsTheRowButMarksItInactive() {
        Tutor created = createTutor("Test Tutor Leaver");

        tutors.deactivate(created.id());

        assertFalse(tutors.findById(created.id()).orElseThrow().active());
    }

    @DisplayName("A tutor without history can be deleted")
    @Test
    void deleteRemovesTutorWithoutHistory() {
        Tutor created = createTutor("Test Tutor Delete");

        tutors.delete(created.id());

        assertTrue(tutors.findById(created.id()).isEmpty());
    }

    @DisplayName("Deleting a tutor with sessions is refused and the row survives")
    @Test
    void deleteOfTutorWithSessionsIsRefusedAndRowSurvives() {
        Tutor adjei = tutors.findByName("Mr Adjei").getFirst();

        RecordInUseException refused =
                assertThrows(RecordInUseException.class, () -> tutors.delete(adjei.id()));

        assertAll(
                () -> assertTrue(refused.getMessage().contains("deactivate it instead")),
                () -> assertTrue(tutors.findById(adjei.id()).isPresent()));
    }

    @DisplayName("Updating a missing tutor is reported, not ignored")
    @Test
    void updateOfMissingTutorIsReportedNotIgnored() {
        Tutor ghost = new Tutor(MISSING_ID, "Nobody", true);

        RecordNotFoundException missing =
                assertThrows(RecordNotFoundException.class, () -> tutors.update(ghost));

        assertTrue(missing.getMessage().contains(String.valueOf(MISSING_ID)));
    }

    @DisplayName("A name containing SQL is treated as plain text")
    @Test
    void nameContainingSqlIsStoredAndMatchedAsPlainText() {
        String hostileName = "x' OR '1'='1";
        Tutor created = createTutor(hostileName);

        List<Tutor> exactMatch = tutors.findByName(hostileName);
        List<Tutor> injectionAttempt = tutors.findByName("' OR '1'='1");

        assertAll(
                () -> assertEquals(List.of(created), exactMatch),
                () -> assertTrue(injectionAttempt.isEmpty(), "must not return every tutor"));
    }

    @DisplayName("Listing all tutors includes a new tutor")
    @Test
    void findAllIncludesANewTutor() {
        Tutor created = createTutor("Test Tutor Listed");

        assertTrue(tutors.findAll().contains(created));
    }

    @DisplayName("Deleting a missing tutor is reported, not ignored")
    @Test
    void deleteOfMissingTutorIsReportedNotIgnored() {
        assertThrows(RecordNotFoundException.class, () -> tutors.delete(MISSING_ID));
    }

    @DisplayName("Deactivating a missing tutor is reported, not ignored")
    @Test
    void deactivateOfMissingTutorIsReportedNotIgnored() {
        assertThrows(RecordNotFoundException.class, () -> tutors.deactivate(MISSING_ID));
    }

    private Tutor createTutor(String name) {
        Tutor created = tutors.create(name);
        createdIds.add(created.id());
        return created;
    }
}
