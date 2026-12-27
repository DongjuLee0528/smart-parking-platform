import 'package:dio/dio.dart';
import '../firebase/firebase_auth_boundary.dart';

final apiClient = createApiClient(FirebaseAuthentication());

Dio createApiClient(FirebaseAuthBoundary auth, {String? baseUrl}) {
  final dio = Dio(BaseOptions(
    baseUrl: baseUrl ?? const String.fromEnvironment(
      'API_BASE_URL', defaultValue: 'http://localhost:8080/api/v1',
    ),
    connectTimeout: const Duration(seconds: 15),
    receiveTimeout: const Duration(seconds: 15),
    followRedirects: false,
  ));
  final service = Uri.parse(dio.options.baseUrl);
  bool isService(RequestOptions options) =>
      options.uri.origin == service.origin &&
      (options.uri.path == service.path ||
          options.uri.path.startsWith('${service.path}/'));

  const sessionKey = 'authSession';
  bool sameSession(RequestOptions options) =>
      options.extra.containsKey(sessionKey) &&
      identical(options.extra[sessionKey], auth.sessionId);

  DioException changedSession(RequestOptions options) => DioException(
    requestOptions: options,
    error: 'The authentication session changed.',
  );

  dio.interceptors.add(InterceptorsWrapper(
    onRequest: (options, handler) async {
      if (!isService(options)) {
        handler.reject(DioException(
          requestOptions: options, error: 'Requests must target the service API.',
        ));
        return;
      }
      try {
        if (!options.extra.containsKey(sessionKey)) {
          options.extra[sessionKey] = auth.sessionId;
        }
        if (!sameSession(options)) {
          handler.reject(changedSession(options));
          return;
        }
        final token = await auth.getIdToken();
        if (!sameSession(options)) {
          handler.reject(changedSession(options));
          return;
        }
        options.headers.remove('Authorization');
        if (token != null && token.isNotEmpty) {
          options.headers['Authorization'] = 'Bearer $token';
        }
        handler.next(options);
      } catch (error) {
        handler.reject(DioException(requestOptions: options, error: error));
      }
    },
    onResponse: (response, handler) {
      if (!sameSession(response.requestOptions)) {
        handler.reject(changedSession(response.requestOptions));
        return;
      }
      handler.next(response);
    },
    onError: (error, handler) async {
      final options = error.requestOptions;
      if (error.response?.statusCode != 401 || !isService(options) ||
          options.extra[sessionKey] == null || !sameSession(options)) {
        handler.next(error);
        return;
      }
      if (options.extra['authRetried'] == true) {
        try { await auth.signOut(); } catch (_) { /* Preserve the API error. */ }
        handler.next(error);
        return;
      }
      try {
        final token = await auth.getIdToken(forceRefresh: true);
        if (!sameSession(options)) {
          handler.next(changedSession(options));
          return;
        }
        if (token == null || token.isEmpty) {
          try { await auth.signOut(); } catch (_) { /* Preserve the API error. */ }
          handler.next(error);
          return;
        }
      } catch (refreshError) {
        handler.next(sameSession(options)
            ? DioException(requestOptions: options, error: refreshError)
            : changedSession(options));
        return;
      }
      if (!sameSession(options)) {
        handler.next(changedSession(options));
        return;
      }
      options.extra['authRetried'] = true;
      try {
        final response = await dio.fetch<dynamic>(options);
        if (!sameSession(options)) {
          handler.next(changedSession(options));
          return;
        }
        handler.resolve(response);
      } on DioException catch (retryError) {
        handler.next(retryError);
      }
    },
  ));
  return dio;
}
