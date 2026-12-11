package com.brightpath.model;

/**
 * A tutor as stored in the tutor table. Leavers are kept with active = false,
 * because their sessions settle billing disputes.
 */
public record Tutor(int id, String name, boolean active) {

    public Tutor {
        if (name == null || name.isBlank()) {
            throw new IllegalArgumentException("Tutor name must not be blank");
        }
    }

    public Tutor withName(String newName) {
        return new Tutor(id, newName, active);
    }
}
