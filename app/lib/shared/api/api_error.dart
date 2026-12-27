import 'package:dio/dio.dart';

class ApiError {
  static String message(Object error, String fallback) =>
      error is DioException && error.response?.statusCode == 403
          ? '접근 권한이 없어요.'
          : fallback;
}
