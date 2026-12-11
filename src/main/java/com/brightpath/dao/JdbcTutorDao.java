package com.brightpath.dao;

import com.brightpath.model.Tutor;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.List;
import java.util.Optional;

public final class JdbcTutorDao implements TutorDao {

    private static final String ENTITY = "Tutor";
    private static final String INSERT =
            "INSERT INTO tutor (name) VALUES (?) RETURNING tutor_id, name, is_active";
    private static final String SELECT_BY_ID =
            "SELECT tutor_id, name, is_active FROM tutor WHERE tutor_id = ?";
    private static final String SELECT_BY_NAME =
            "SELECT tutor_id, name, is_active FROM tutor WHERE name = ? ORDER BY tutor_id";
    private static final String SELECT_ALL =
            "SELECT tutor_id, name, is_active FROM tutor ORDER BY tutor_id";
    private static final String UPDATE =
            "UPDATE tutor SET name = ?, is_active = ? WHERE tutor_id = ?";
    private static final String DEACTIVATE =
            "UPDATE tutor SET is_active = FALSE WHERE tutor_id = ?";
    private static final String DELETE = "DELETE FROM tutor WHERE tutor_id = ?";

    private final JdbcRunner jdbc;

    public JdbcTutorDao(ConnectionFactory connections) {
        this.jdbc = new JdbcRunner(connections);
    }

    @Override
    public Tutor create(String name) {
        return jdbc.insertReturning(
                new SqlCommand(INSERT, "Creating tutor '%s'".formatted(name)),
                JdbcTutorDao::toTutor, name);
    }

    @Override
    public Optional<Tutor> findById(int id) {
        SqlCommand command = new SqlCommand(SELECT_BY_ID, "Finding tutor " + id);
        return jdbc.query(command, JdbcTutorDao::toTutor, id).stream().findFirst();
    }

    @Override
    public List<Tutor> findByName(String name) {
        return jdbc.query(
                new SqlCommand(SELECT_BY_NAME, "Finding tutors named '%s'".formatted(name)),
                JdbcTutorDao::toTutor, name);
    }

    @Override
    public List<Tutor> findAll() {
        return jdbc.query(new SqlCommand(SELECT_ALL, "Listing tutors"), JdbcTutorDao::toTutor);
    }

    @Override
    public void update(Tutor tutor) {
        jdbc.updateOne(new SqlCommand(UPDATE, "Updating tutor " + tutor.id()),
                new RecordKey(ENTITY, tutor.id()), tutor.name(), tutor.active(), tutor.id());
    }

    @Override
    public void deactivate(int id) {
        jdbc.updateOne(new SqlCommand(DEACTIVATE, "Deactivating tutor " + id),
                new RecordKey(ENTITY, id), id);
    }

    @Override
    public void delete(int id) {
        jdbc.updateOne(new SqlCommand(DELETE, "Deleting tutor " + id),
                new RecordKey(ENTITY, id), id);
    }

    private static Tutor toTutor(ResultSet row) throws SQLException {
        return new Tutor(row.getInt("tutor_id"), row.getString("name"),
                row.getBoolean("is_active"));
    }
}
