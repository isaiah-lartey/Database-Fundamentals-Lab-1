package com.brightpath.dao;

import com.brightpath.model.Student;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.List;
import java.util.Optional;

public final class JdbcStudentDao implements StudentDao {

    private static final String ENTITY = "Student";
    private static final String INSERT =
            "INSERT INTO student (name) VALUES (?) RETURNING student_id, name, is_active";
    private static final String SELECT_BY_ID =
            "SELECT student_id, name, is_active FROM student WHERE student_id = ?";
    private static final String SELECT_BY_NAME =
            "SELECT student_id, name, is_active FROM student WHERE name = ? ORDER BY student_id";
    private static final String SELECT_ALL =
            "SELECT student_id, name, is_active FROM student ORDER BY student_id";
    private static final String UPDATE =
            "UPDATE student SET name = ?, is_active = ? WHERE student_id = ?";
    private static final String DEACTIVATE =
            "UPDATE student SET is_active = FALSE WHERE student_id = ?";
    private static final String DELETE = "DELETE FROM student WHERE student_id = ?";

    private final JdbcRunner jdbc;

    public JdbcStudentDao(ConnectionFactory connections) {
        this.jdbc = new JdbcRunner(connections);
    }

    @Override
    public Student create(String name) {
        return jdbc.insertReturning(
                new SqlCommand(INSERT, "Creating student '%s'".formatted(name)),
                JdbcStudentDao::toStudent, name);
    }

    @Override
    public Optional<Student> findById(int id) {
        SqlCommand command = new SqlCommand(SELECT_BY_ID, "Finding student " + id);
        return jdbc.query(command, JdbcStudentDao::toStudent, id).stream().findFirst();
    }

    @Override
    public List<Student> findByName(String name) {
        return jdbc.query(
                new SqlCommand(SELECT_BY_NAME, "Finding students named '%s'".formatted(name)),
                JdbcStudentDao::toStudent, name);
    }

    @Override
    public List<Student> findAll() {
        SqlCommand command = new SqlCommand(SELECT_ALL, "Listing students");
        return jdbc.query(command, JdbcStudentDao::toStudent);
    }

    @Override
    public void update(Student student) {
        jdbc.updateOne(new SqlCommand(UPDATE, "Updating student " + student.id()),
                new RecordKey(ENTITY, student.id()),
                student.name(), student.active(), student.id());
    }

    @Override
    public void deactivate(int id) {
        jdbc.updateOne(new SqlCommand(DEACTIVATE, "Deactivating student " + id),
                new RecordKey(ENTITY, id), id);
    }

    @Override
    public void delete(int id) {
        jdbc.updateOne(new SqlCommand(DELETE, "Deleting student " + id),
                new RecordKey(ENTITY, id), id);
    }

    private static Student toStudent(ResultSet row) throws SQLException {
        return new Student(row.getInt("student_id"), row.getString("name"),
                row.getBoolean("is_active"));
    }
}
