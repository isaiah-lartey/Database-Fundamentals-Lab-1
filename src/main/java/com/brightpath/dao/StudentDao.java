package com.brightpath.dao;

import com.brightpath.model.Student;
import java.util.List;
import java.util.Optional;

public interface StudentDao {

    /** Inserts an active student and returns it with the id the database generated. */
    Student create(String name);

    Optional<Student> findById(int id);

    /** Exact-name match; the name is always bound as a parameter, never pasted into SQL. */
    List<Student> findByName(String name);

    List<Student> findAll();

    /** Saves name and active flag. Throws RecordNotFoundException if the id does not exist. */
    void update(Student student);

    /** Soft delete: marks the student inactive and keeps their history. */
    void deactivate(int id);

    /**
     * Hard delete, only for a student with no sessions, rates or guardians. Throws
     * RecordInUseException when history exists (ON DELETE RESTRICT).
     */
    void delete(int id);
}
