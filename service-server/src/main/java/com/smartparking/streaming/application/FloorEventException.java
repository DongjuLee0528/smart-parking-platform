package com.smartparking.streaming.application;

import com.smartparking.global.error.ErrorCode;

public class FloorEventException extends RuntimeException {
    private final ErrorCode code;

    public FloorEventException(String message) {
        this(ErrorCode.PARKING_FLOOR_NOT_FOUND, message);
    }

    public FloorEventException(ErrorCode code, String message) {
        super(message);
        this.code = code;
    }

    public ErrorCode code() {
        return code;
    }
}
