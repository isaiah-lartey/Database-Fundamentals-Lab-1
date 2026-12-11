package com.brightpath;

import com.brightpath.dao.ConnectionFactory;
import com.brightpath.dao.DatabaseConfig;
import com.brightpath.dao.DriverManagerConnectionFactory;
import com.brightpath.dao.JdbcStudentDao;
import com.brightpath.dao.JdbcTutorDao;
import com.brightpath.dao.RecordInUseException;
import com.brightpath.dao.StudentDao;
import com.brightpath.dao.TutorDao;
import com.brightpath.model.Student;
import com.brightpath.model.Tutor;

/**
 * Exercises create, read, update and delete for both DAOs against the seeded database,
 * then shows the two refusals the business cares about. Leaves the data as it found it.
 */
public final class Demo {

    private static final String INJECTION_ATTEMPT = "' OR '1'='1";

    private Demo() {
    }

    public static void main(String[] args) {
        ConnectionFactory connections =
                new DriverManagerConnectionFactory(DatabaseConfig.fromEnvironment());
        TutorDao tutors = new JdbcTutorDao(connections);
        StudentDao students = new JdbcStudentDao(connections);

        runTutorCrud(tutors);
        runStudentCrud(students);
        showDeleteWithHistoryIsRefused(students);
        showInjectionAttemptIsJustData(tutors);
    }

    private static void runTutorCrud(TutorDao tutors) {
        System.out.println("== Tutor CRUD");
        Tutor created = tutors.create("Ms Demo");
        System.out.println("created: " + created);
        System.out.println("read:    " + tutors.findById(created.id()).orElseThrow());
        tutors.update(created.withName("Ms Demo-Mensah"));
        System.out.println("updated: " + tutors.findById(created.id()).orElseThrow());
        tutors.delete(created.id());
        System.out.println("deleted: found again? " + tutors.findById(created.id()).isPresent());
        System.out.println("all tutors: " + tutors.findAll().size());
    }

    private static void runStudentCrud(StudentDao students) {
        System.out.println("== Student CRUD");
        Student created = students.create("Ama Demo");
        System.out.println("created: " + created);
        students.update(created.withName("Ama Demo-Boateng"));
        System.out.println("updated: " + students.findById(created.id()).orElseThrow());
        students.delete(created.id());
        System.out.println("deleted: found again? " + students.findById(created.id()).isPresent());
    }

    private static void showDeleteWithHistoryIsRefused(StudentDao students) {
        System.out.println("== Delete a student with history (Kojo Mensah)");
        Student kojo = students.findByName("Kojo Mensah").stream()
        .findFirst()
        .orElseThrow(() -> new IllegalStateException(
                "seed row missing: no student named 'Kojo Mensah'. Run sql/seed.sql first."));
        try {
            students.delete(kojo.id());
        } catch (RecordInUseException refused) {
            System.out.println("refused: " + refused.getMessage());
            students.deactivate(kojo.id());
            Student deactivated = students.findById(kojo.id()).orElseThrow();
            System.out.println("deactivated instead: " + deactivated);
            students.update(kojo);
            System.out.println("restored: " + students.findById(kojo.id()).orElseThrow());
        }
    }

    private static void showInjectionAttemptIsJustData(TutorDao tutors) {
        System.out.println("== Search tutors by name with " + INJECTION_ATTEMPT);
        System.out.println("matches: " + tutors.findByName(INJECTION_ATTEMPT).size()
                + " (the input is bound as a value, so it matches no tutor)");
    }
}
