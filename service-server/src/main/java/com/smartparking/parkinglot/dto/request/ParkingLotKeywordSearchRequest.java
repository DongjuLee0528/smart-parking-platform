package com.smartparking.parkinglot.dto.request;

public record ParkingLotKeywordSearchRequest(String keyword, Double lat, Double lng, int page, int size) {
}
