package com.brightpath.model;

/**
 * A student as stored in the student table. Leavers are kept with active = false,
 * because their sessions and rate history settle billing disputes.
 */
public record Student(int id, String name, boolean active) {

    public Student {
        if (name == null || name.isBlank()) {
            throw new IllegalArgumentException("Student name must not be blank");
        }
    }

    public Student withName(String newName) {
        return new Student(id, newName, active);
    }
}
