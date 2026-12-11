package com.brightpath.dao;

/**
 * A delete was refused because history still references the row (ON DELETE RESTRICT).
 * The caller should deactivate the record instead of deleting it.
 */
public class RecordInUseException extends DataAccessException {

    public RecordInUseException(String attempted, Throwable cause) {
        super(attempted + " refused: the record has history; deactivate it instead", cause);
    }
}
