package com.brightpath.dao;

import com.brightpath.model.Tutor;
import java.util.List;
import java.util.Optional;

public interface TutorDao {

    /** Inserts an active tutor and returns it with the id the database generated. */
    Tutor create(String name);

    Optional<Tutor> findById(int id);

    /** Exact-name match; the name is always bound as a parameter, never pasted into SQL. */
    List<Tutor> findByName(String name);

    List<Tutor> findAll();

    /** Saves name and active flag. Throws RecordNotFoundException if the id does not exist. */
    void update(Tutor tutor);

    /** Soft delete: marks the tutor inactive and keeps their history. */
    void deactivate(int id);

    /**
     * Hard delete, only for a tutor with no sessions or subjects. Throws
     * RecordInUseException when history exists (ON DELETE RESTRICT).
     */
    void delete(int id);
}
