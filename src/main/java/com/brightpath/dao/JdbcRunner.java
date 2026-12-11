package com.brightpath.dao;

import java.sql.Connection;
import java.sql.PreparedStatement;
import java.sql.ResultSet;
import java.sql.SQLException;
import java.util.ArrayList;
import java.util.List;

/**
 * The only place that touches JDBC resources. Every value is bound with setObject on a
 * PreparedStatement, and every Connection, Statement and ResultSet is closed by
 * try-with-resources on every path. Nothing JDBC leaks out to callers.
 */
final class JdbcRunner {

    private final ConnectionFactory connections;

    JdbcRunner(ConnectionFactory connections) {
        this.connections = connections;
    }

    <T> List<T> query(SqlCommand command, RowMapper<T> mapper, Object... parameters) {
        try (Connection connection = connections.open();
             PreparedStatement statement = connection.prepareStatement(command.sql())) {
            bind(statement, parameters);
            return readAll(statement, mapper);
        } catch (SQLException e) {
            throw SqlFailures.translate(command.attempted(), e);
        }
    }

    /** Runs INSERT ... RETURNING and maps the single row it returns. */
    <T> T insertReturning(SqlCommand command, RowMapper<T> mapper, Object... parameters) {
        return query(command, mapper, parameters).getFirst();
    }

    /** Runs an UPDATE or DELETE that must hit the row identified by the key. */
    void updateOne(SqlCommand command, RecordKey key, Object... parameters) {
        if (execute(command, parameters) == 0) {
            throw new RecordNotFoundException(key.entity(), key.id());
        }
    }

    private int execute(SqlCommand command, Object... parameters) {
        try (Connection connection = connections.open();
             PreparedStatement statement = connection.prepareStatement(command.sql())) {
            bind(statement, parameters);
            return statement.executeUpdate();
        } catch (SQLException e) {
            throw SqlFailures.translate(command.attempted(), e);
        }
    }

    private static <T> List<T> readAll(PreparedStatement statement, RowMapper<T> mapper)
            throws SQLException {
        try (ResultSet rows = statement.executeQuery()) {
            List<T> results = new ArrayList<>();
            while (rows.next()) {
                results.add(mapper.map(rows));
            }
            return List.copyOf(results);
        }
    }

    private static void bind(PreparedStatement statement, Object... parameters)
            throws SQLException {
        for (int i = 0; i < parameters.length; i++) {
            statement.setObject(i + 1, parameters[i]);
        }
    }
}
