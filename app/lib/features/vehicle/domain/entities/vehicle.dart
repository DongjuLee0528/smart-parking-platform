class Vehicle {
  const Vehicle({
    required this.id,
    required this.plateNumber,
    required this.nickname,
    required this.isPrimary,
    required this.version,
    required this.createdAt,
    required this.updatedAt,
  });

  final String id;
  final String plateNumber;
  final String nickname;
  final bool isPrimary;
  final int version;
  final DateTime createdAt;
  final DateTime updatedAt;
}

class VehiclePage {
  const VehiclePage({
    required this.items,
    required this.page,
    required this.size,
    required this.totalElements,
  });

  final List<Vehicle> items;
  final int page;
  final int size;
  final int totalElements;

  bool get hasMore => (page + 1) * size < totalElements;
}

class VehicleRegistration {
  const VehicleRegistration._({
    required this.plateNumber,
    required this.nickname,
    required this.isPrimary,
  });

  static const maxNicknameLength = 100;
  static final _platePattern = RegExp(r'^(?:[가-힣]{2})?[0-9]{2,3}[가-힣][0-9]{4}$');

  final String plateNumber;
  final String nickname;
  final bool isPrimary;

  static String normalizePlate(String value) =>
      value.trim().replaceAll('-', '').replaceAll(' ', '');

  static bool isValidPlate(String value) =>
      _platePattern.hasMatch(normalizePlate(value));

  factory VehicleRegistration({
    required String plateNumber,
    String nickname = '',
    bool isPrimary = false,
  }) {
    final normalized = normalizePlate(plateNumber);
    final trimmedNickname = nickname.trim();
    if (!isValidPlate(normalized)) {
      throw const FormatException('Invalid vehicle plate number');
    }
    if (trimmedNickname.length > maxNicknameLength) {
      throw const FormatException('Invalid vehicle nickname');
    }
    return VehicleRegistration._(
      plateNumber: normalized,
      nickname: trimmedNickname,
      isPrimary: isPrimary,
    );
  }
}
