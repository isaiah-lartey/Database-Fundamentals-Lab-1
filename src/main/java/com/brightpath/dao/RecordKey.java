package com.brightpath.dao;

/** Identifies the one row an update or delete is meant to change. */
record RecordKey(String entity, int id) {
}
