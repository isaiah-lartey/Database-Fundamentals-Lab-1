package com.brightpath.dao;

/** A parameterised statement and a description of what it is attempting, for error messages. */
record SqlCommand(String sql, String attempted) {
}
