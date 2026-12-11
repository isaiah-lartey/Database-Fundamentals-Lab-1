package com.brightpath.dao;

import java.sql.ResultSet;
import java.sql.SQLException;

/** Turns the current row of a ResultSet into a domain object. */
@FunctionalInterface
interface RowMapper<T> {

    T map(ResultSet row) throws SQLException;
}
