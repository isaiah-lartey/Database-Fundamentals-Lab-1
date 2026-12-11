package com.brightpath.dao;

/**
 * An update or delete named an id that does not exist, so nothing was changed.
 */
public class RecordNotFoundException extends DataAccessException {

    public RecordNotFoundException(String entity, int id) {
        super(entity + " " + id + " does not exist");
    }
}
